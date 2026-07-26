/*  Motorista Pro — configuração do Supabase
 *  ------------------------------------------------------------------
 *  Cole aqui a URL e a chave "anon public" do seu projeto.
 *  Onde encontrar: Supabase → Project Settings → API
 *    - Project URL      → url
 *    - anon public key  → anonKey   (pode ficar no frontend; o RLS protege os dados)
 *
 *  Enquanto estiver com "COLE_AQUI...", o app roda em MODO DEMONSTRAÇÃO
 *  (dados só no navegador). Ao preencher, ativa login real e multiusuário.
 */
window.SUPABASE_CONFIG = {
  url: "COLE_AQUI_SUA_PROJECT_URL",      // ex.: https://abcxyz.supabase.co
  anonKey: "COLE_AQUI_SUA_ANON_KEY"      // ex.: eyJhbGciOiJI...
};
