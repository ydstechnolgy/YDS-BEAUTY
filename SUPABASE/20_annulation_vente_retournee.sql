-- =====================================================================
-- 20 : annuler une vente sans remettre deux fois le stock
-- Une vente dont des articles ont déjà été retournés ne remet en stock
-- que ce qui n'a pas encore été retourné.
-- A lancer une seule fois dans Supabase > SQL Editor (après le 04 et le 14).
-- =====================================================================

create or replace function cancel_sale(p_sale_id uuid, p_reason text default null)
returns void
language plpgsql security invoker set search_path = public as $$
declare
  v_shop    uuid;
  v_ticket  text;
  v_status  sale_status;
  v_rendu   integer;
  v_a_remettre integer;
  ligne     record;
begin
  select shop_id, ticket_number, status into v_shop, v_ticket, v_status
    from sales where id = p_sale_id for update;
  if v_shop is null then raise exception 'Vente introuvable'; end if;
  if not is_shop_owner(v_shop) then
    raise exception 'Seule la patronne peut annuler une vente';
  end if;
  if v_status <> 'completed' then raise exception 'Cette vente est déjà annulée'; end if;

  for ligne in select product_id, lot_id, quantity from sale_items where sale_id = p_sale_id loop
    -- Quantité déjà retournée sur cette vente (remise en stock ou non) :
    -- ces articles ne sont pas revenus une seconde fois.
    select coalesce(sum(ri.quantity), 0) into v_rendu
      from sale_return_items ri
      join sale_returns r on r.id = ri.return_id
      where r.sale_id = p_sale_id and ri.product_id = ligne.product_id;

    v_a_remettre := ligne.quantity - v_rendu;

    if v_a_remettre > 0 and ligne.lot_id is not null then
      update stock_lots set quantity = quantity + v_a_remettre where id = ligne.lot_id;
      insert into stock_movements (shop_id, product_id, lot_id, type, quantity, reason, user_id)
      values (v_shop, ligne.product_id, ligne.lot_id, 'return', v_a_remettre,
              'Annulation ticket ' || v_ticket || coalesce(' : ' || p_reason, ''), auth.uid());
    end if;
  end loop;

  update sales set status = 'cancelled' where id = p_sale_id;
end $$;

-- Même réglages que les scripts 04 et 14 (appel réservé à la patronne)
alter function cancel_sale(uuid, text) security definer;
revoke execute on function cancel_sale(uuid, text) from public, anon;
grant execute on function cancel_sale(uuid, text) to authenticated;
