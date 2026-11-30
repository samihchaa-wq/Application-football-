-- Audit adverse n°4 : un nom de club « <script>… » était accepté et stocké tel
-- quel. L'appli ne l'exécute pas, mais un e-mail ou une page web future pourrait
-- l'afficher. On refuse les chevrons dans le nom et le nom court.
-- NOT VALID : les clubs existants ne sont pas revérifiés (un club de test peut
-- encore porter un tel nom) ; toute création ou modification est contrôlée.

alter table public.clubs
  add constraint clubs_name_no_markup
    check (name !~ '[<>]') not valid,
  add constraint clubs_short_name_no_markup
    check (short_name !~ '[<>]') not valid;
