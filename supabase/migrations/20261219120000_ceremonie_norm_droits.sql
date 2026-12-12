-- Correctif de 20261219110000 : la fonction privée de normalisation des noms
-- restait exécutable par PUBLIC (test security_surface_contract).
revoke all on function private.ballondor_norm(text) from public, anon, authenticated;
grant execute on function private.ballondor_norm(text) to club_scope;
