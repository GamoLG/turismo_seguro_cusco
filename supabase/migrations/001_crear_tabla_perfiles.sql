-- ============================================================================
-- Turismo Seguro Cusco - Tabla de perfiles de usuario
-- ----------------------------------------------------------------------------
-- La autenticación la gestiona Firebase Auth (Google / correo). Supabase
-- valida el ID token de Firebase (integración "Third-Party Auth: Firebase"),
-- por lo que auth.jwt() ->> 'sub' es el UID de Firebase del usuario.
--
-- Cómo ejecutar: Supabase Dashboard > SQL Editor > New query > pegar > Run.
-- ============================================================================

create table if not exists public.perfiles (
  id              text        primary key,          -- UID de Firebase Auth
  nombre_completo text        not null check (char_length(trim(nombre_completo)) > 0),
  email           text        not null check (position('@' in email) > 1),
  fecha_registro  timestamptz not null default now()
);

comment on table public.perfiles is
  'Perfil de cada turista autenticado con Firebase Auth (1 fila por UID).';

alter table public.perfiles enable row level security;

-- Función auxiliar: devuelve el UID solo si el token fue emitido por el
-- proyecto de Firebase de la app; en cualquier otro caso devuelve NULL.
create or replace function public.uid_firebase()
returns text
language sql
stable
as $$
  select case
    when auth.jwt() ->> 'iss' = 'https://securetoken.google.com/turismo-seguro-cusco'
     and auth.jwt() ->> 'aud' = 'turismo-seguro-cusco'
    then auth.jwt() ->> 'sub'
  end
$$;

-- Firebase no envía el claim "role", por lo que Supabase atiende la petición
-- con el rol "anon". Las políticas aplican a ambos roles, pero siempre exigen
-- un token válido de Firebase cuyo UID coincida con la fila.
drop policy if exists "perfiles_select_propio" on public.perfiles;
create policy "perfiles_select_propio" on public.perfiles
  for select to anon, authenticated
  using (id = public.uid_firebase());

drop policy if exists "perfiles_insert_propio" on public.perfiles;
create policy "perfiles_insert_propio" on public.perfiles
  for insert to anon, authenticated
  with check (id = public.uid_firebase());

drop policy if exists "perfiles_update_propio" on public.perfiles;
create policy "perfiles_update_propio" on public.perfiles
  for update to anon, authenticated
  using (id = public.uid_firebase())
  with check (id = public.uid_firebase());

drop policy if exists "perfiles_delete_propio" on public.perfiles;
create policy "perfiles_delete_propio" on public.perfiles
  for delete to anon, authenticated
  using (id = public.uid_firebase());
