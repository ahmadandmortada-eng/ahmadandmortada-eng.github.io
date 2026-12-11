-- =====================================================================
-- Order cleanup + hiding + fixes for "quantity", "price_usd" and "promo_code" errors (run after setup8.sql, before setup10.sql)
-- This file was missing from the project: the site calls cancel_order, hide_order,
-- admin_hide_order and admin_delete_order and reads hidden_by_user / hidden_by_admin,
-- but none of them were defined. It is safe to run more than once.
-- =====================================================================

-- 1) Hide flags on orders
alter table public.orders add column if not exists hidden_by_user  boolean not null default false;
alter table public.orders add column if not exists hidden_by_admin boolean not null default false;

-- 2) Safety net for: ERROR: column "quantity" does not exist
--    The order quantity column is called "qty". Any older function/view/trigger in your database that still
--    says "quantity" now finds a read-only column that mirrors qty.
alter table public.orders add column if not exists quantity integer generated always as (qty) stored;

-- 3) The buyer cancels an order that is still waiting for payment (its held units are released automatically)
create or replace function public.cancel_order(p_order uuid)
returns void language plpgsql security definer set search_path = public as $$
begin
  update public.orders set status = 'cancelled'
  where id = p_order and user_id = auth.uid() and status = 'pending';
  if not found then raise exception 'This order cannot be cancelled.'; end if;
end $$;
grant execute on function public.cancel_order(uuid) to authenticated;

-- 4) The buyer removes a finished order from their own list (the order itself is kept)
create or replace function public.hide_order(p_order uuid)
returns void language plpgsql security definer set search_path = public as $$
begin
  update public.orders set hidden_by_user = true
  where id = p_order and user_id = auth.uid() and status in ('cancelled','expired','rejected','paid');
  if not found then raise exception 'This order cannot be removed.'; end if;
end $$;
grant execute on function public.hide_order(uuid) to authenticated;

-- 5) Admin: hide / unhide an order in the admin list
create or replace function public.admin_hide_order(p_order uuid, p_hidden boolean)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.is_admin() then raise exception 'Not allowed.'; end if;
  update public.orders set hidden_by_admin = coalesce(p_hidden, true) where id = p_order;
end $$;
grant execute on function public.admin_hide_order(uuid, boolean) to authenticated;

-- 6) Admin: delete an order permanently (paid orders are kept)
create or replace function public.admin_delete_order(p_order uuid)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.is_admin() then raise exception 'Not allowed.'; end if;
  delete from public.orders where id = p_order and status <> 'paid';
  if not found then raise exception 'Paid orders cannot be deleted.'; end if;
end $$;
grant execute on function public.admin_delete_order(uuid) to authenticated;

-- 7) Re-install the CURRENT versions of the order functions and the product list view.
--    (An older copy in your database used pr.price_usd, a column that does not exist: the price is "price" + "currency".)
create or replace view public.products_public as
select p.id, p.category, p.title, p.description, p.price_dzd, p.image_url, p.details, p.created_at, p.stock,
  greatest(p.stock - coalesce((
    select sum(o.qty) from public.orders o
    where o.product_id = p.id and (o.status = 'awaiting_review' or (o.status = 'pending' and o.expires_at > now()))
  ), 0), 0)::int as available,
  coalesce((select sum(o.qty) from public.orders o where o.product_id = p.id and o.status = 'paid'), 0)::int as sold,
  p.price, p.currency, p.min_qty, p.pay_methods, p.slug
from public.products p where p.is_active;
grant select on public.products_public to anon, authenticated;
drop function if exists public.create_order(uuid, text);
create or replace function public.create_order(p_product uuid, p_method text, p_qty integer default 1, p_promo text default null)
returns public.orders language plpgsql security definer set search_path = public as $$
declare pr public.products; o public.orders; held int; rate numeric; pct int := 0; v_code text := null;
        cur numeric; total numeric; usd numeric; dzd numeric;
begin
  if auth.uid() is null then raise exception 'Please sign in first.'; end if;
  if p_qty is null or p_qty < 1 or p_qty > 1000 then raise exception 'Invalid quantity.'; end if;
  update public.orders set status = 'expired' where status = 'pending' and expires_at < now();

  select * into pr from public.products where id = p_product and is_active for update;   -- locks this product
  if not found or pr.stock <= 0 then raise exception 'This item is sold out.'; end if;
  if not (p_method = any (pr.pay_methods)) then raise exception 'This payment method is not available for this item.'; end if;
  if p_qty < pr.min_qty then raise exception 'The minimum order for this item is % units.', pr.min_qty; end if;

  -- this buyer's existing open order: keep it if it is under review or already has a payment address, otherwise replace it
  select * into o from public.orders where product_id = pr.id and user_id = auth.uid() and status in ('pending','awaiting_review') limit 1;
  if found then
    if o.status = 'awaiting_review' or o.provider_payment_id is not null then return o; end if;
    update public.orders set status = 'cancelled' where id = o.id;
  end if;

  select coalesce(sum(qty), 0) into held from public.orders where product_id = pr.id and status in ('pending','awaiting_review');
  if p_qty > pr.stock - held then raise exception 'Only % unit(s) available right now.', greatest(pr.stock - held, 0); end if;

  select value::numeric into rate from public.settings where key = 'dzd_per_usd';
  if rate is null or rate <= 0 then raise exception 'Exchange rate is not set.'; end if;

  if p_promo is not null and trim(p_promo) <> '' then
    select percent, upper(code) into pct, v_code from public.promo_codes where upper(code) = upper(trim(p_promo)) and is_active;
    if not found then raise exception 'Invalid promo code.'; end if;
  end if;

  cur := pr.price * p_qty * (100 - pct) / 100;
  if pr.currency = 'DZD' then total := ceil(cur); dzd := total; usd := ceil(total / rate * 100) / 100;
  else total := round(cur, 2); usd := total; dzd := ceil(total * rate); end if;

  insert into public.orders (user_id, user_email, product_id, product_title, amount_dzd, amount_usd, amount, currency, unit_price, qty,
                             discount_code, discount_pct, method, reference)
  values (auth.uid(), (select email from auth.users where id = auth.uid()), pr.id, pr.title, dzd::integer, usd, total, pr.currency, pr.price, p_qty,
          v_code, pct, p_method, 'RS-' || upper(substr(md5(gen_random_uuid()::text), 1, 6)))
  returning * into o;
  return o;
end $$;
grant execute on function public.create_order(uuid, text, integer, text) to authenticated;
create or replace function public.settle_order(p_order uuid)
returns void language plpgsql security definer set search_path = public as $$
declare pid uuid; q int;
begin
  update public.orders set status = 'paid', paid_at = now()
  where id = p_order and status in ('pending','awaiting_review','expired')
  returning product_id, qty into pid, q;
  if pid is null then return; end if;
  update public.products set stock = greatest(stock - q, 0), is_sold = (stock - q <= 0) where id = pid;
  update public.product_codes set order_id = p_order
  where id in (select id from public.product_codes where product_id = pid and order_id is null order by created_at limit q for update skip locked);
end $$;
revoke all on function public.settle_order(uuid) from public, anon, authenticated;
grant execute on function public.settle_order(uuid) to service_role;
create or replace function public.get_delivery(p_order uuid)
returns text language sql security definer set search_path = public stable as $$
  select coalesce(
    (select string_agg(c.content, E'\n' order by c.created_at) from public.product_codes c join public.orders o on o.id = c.order_id
      where o.id = p_order and o.user_id = auth.uid() and o.status = 'paid'),
    (select s.content from public.product_secrets s join public.orders o on o.product_id = s.product_id
      where o.id = p_order and o.user_id = auth.uid() and o.status = 'paid')
  );
$$;
grant execute on function public.get_delivery(uuid) to authenticated;

-- 8) Remove stale triggers on orders.
--    An old trigger in your database read NEW.promo_code (the column is "discount_code") and broke every new order.
--    This project defines NO triggers on public.orders, so anything found here is a leftover and is dropped.
do $$
declare t record;
begin
  for t in select tgname from pg_trigger
           where tgrelid = 'public.orders'::regclass and not tgisinternal
  loop
    execute format('drop trigger if exists %I on public.orders', t.tgname);
    raise notice 'Dropped stale trigger % on public.orders', t.tgname;
  end loop;
end $$;
