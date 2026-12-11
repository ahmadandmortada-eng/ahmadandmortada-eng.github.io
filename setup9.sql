-- =====================================================================
-- Order cleanup + hiding + "quantity" fix (run once, after setup8.sql and before setup10.sql)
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
