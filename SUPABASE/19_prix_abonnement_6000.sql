-- =====================================================================
-- 19 : abonnement mensuel passe a 6 000 FCFA
-- A lancer UNE SEULE FOIS dans Supabase > SQL Editor, apres la mise
-- a jour de l'application.
-- Met le prix mensuel de toutes les boutiques existantes a 6 000 FCFA.
-- =====================================================================

update subscriptions
set monthly_price = 6000
where monthly_price <> 6000;

-- Bilan : nombre de boutiques et prix actuel
select count(*) as boutiques, min(monthly_price) as prix_min, max(monthly_price) as prix_max
from subscriptions;
