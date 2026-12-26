import { SUPABASE_ANON_KEY, SUPABASE_URL } from "./supabase-config.js";

const SESSION_KEY = "shimel_supabase_session";
const baseUrl = SUPABASE_URL.replace(/\/+$/, "");

export function isSupabaseConfigured() {
  return Boolean(
    baseUrl.startsWith("https://") &&
    !baseUrl.includes("YOUR-PROJECT") &&
    SUPABASE_ANON_KEY &&
    !SUPABASE_ANON_KEY.includes("YOUR_SUPABASE")
  );
}

function getSession() {
  try {
    return JSON.parse(sessionStorage.getItem(SESSION_KEY) || "null");
  } catch {
    sessionStorage.removeItem(SESSION_KEY);
    return null;
  }
}

function authHeaders() {
  const session = getSession();
  return {
    apikey: SUPABASE_ANON_KEY,
    Authorization: `Bearer ${session?.access_token || SUPABASE_ANON_KEY}`
  };
}

export async function supabaseRequest(path, { method = "GET", body, headers = {} } = {}) {
  if (!isSupabaseConfigured()) {
    throw new Error("Supabase n’est pas configuré. Renseignez l’URL du projet et sa clé publique dans supabase-config.js.");
  }

  const response = await fetch(`${baseUrl}/rest/v1/${path}`, {
    method,
    headers: {
      ...authHeaders(),
      ...(body === undefined ? {} : { "Content-Type": "application/json" }),
      ...headers
    },
    ...(body === undefined ? {} : { body: JSON.stringify(body) })
  });

  if (!response.ok) {
    let message = `Erreur Supabase (${response.status}).`;
    try {
      const error = await response.json();
      message = error.message || error.msg || error.error_description || message;
    } catch {
      // Keep the HTTP error when the response has no JSON body.
    }
    throw new Error(message);
  }

  if (response.status === 204) return null;
  const responseBody = await response.text();
  return responseBody ? JSON.parse(responseBody) : null;
}

export async function signInAdmin(email, password) {
  if (!isSupabaseConfigured()) {
    throw new Error("Supabase n’est pas configuré. Complétez supabase-config.js.");
  }

  const response = await fetch(`${baseUrl}/auth/v1/token?grant_type=password`, {
    method: "POST",
    headers: {
      apikey: SUPABASE_ANON_KEY,
      "Content-Type": "application/json"
    },
    body: JSON.stringify({ email, password })
  });

  const session = await response.json();
  if (!response.ok) {
    throw new Error(session.msg || session.message || session.error_description || "Connexion refusée.");
  }

  sessionStorage.setItem(SESSION_KEY, JSON.stringify(session));
  try {
    await requireAdmin();
  } catch (error) {
    signOutAdmin();
    throw error;
  }
}

export async function requireAdmin() {
  const session = getSession();
  if (!session?.access_token) throw new Error("Veuillez vous connecter.");

  const response = await fetch(`${baseUrl}/auth/v1/user`, {
    headers: {
      apikey: SUPABASE_ANON_KEY,
      Authorization: `Bearer ${session.access_token}`
    }
  });
  if (!response.ok) {
    signOutAdmin();
    throw new Error("Session expirée. Veuillez vous reconnecter.");
  }

  const user = await response.json();
  const administrators = await supabaseRequest(
    `administrators?select=user_id&user_id=eq.${encodeURIComponent(user.id)}&limit=1`
  );
  if (!administrators.length) throw new Error("Ce compte n’a pas les droits d’administration.");
  return user;
}

export function signOutAdmin() {
  sessionStorage.removeItem(SESSION_KEY);
}

export async function uploadProjectImage(file) {
  if (!isSupabaseConfigured()) {
    throw new Error("Supabase n’est pas configuré. Complétez supabase-config.js.");
  }

  const safeName = file.name.replace(/[^a-zA-Z0-9._-]/g, "-");
  const path = `${crypto.randomUUID()}-${safeName}`;
  const response = await fetch(`${baseUrl}/storage/v1/object/project-images/${path}`, {
    method: "POST",
    headers: {
      ...authHeaders(),
      "Content-Type": file.type,
      "x-upsert": "false"
    },
    body: file
  });

  if (!response.ok) {
    let message = `Échec de l’envoi de l’image (${response.status}).`;
    try {
      const error = await response.json();
      message = error.message || message;
    } catch {
      // Keep the HTTP error when the response has no JSON body.
    }
    throw new Error(message);
  }

  return `${baseUrl}/storage/v1/object/public/project-images/${encodeURIComponent(path)}`;
}
