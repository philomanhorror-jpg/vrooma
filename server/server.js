import { createHmac, randomBytes, scryptSync, timingSafeEqual } from 'node:crypto';
import http from 'node:http';

const port = Number(process.env.PORT ?? 8080);
const supabaseUrl = mustGetEnv('SUPABASE_URL');
const supabaseServiceRoleKey = mustGetEnv('SUPABASE_SERVICE_ROLE_KEY');
const jwtSecret = mustGetEnv('JWT_SECRET');

const jsonHeaders = {
  'content-type': 'application/json; charset=utf-8',
};

http
  .createServer(async (req, res) => {
    try {
      if (req.method === 'OPTIONS') {
        return send(res, 204, null);
      }

      const url = new URL(req.url ?? '/', `http://${req.headers.host}`);

      if (req.method === 'GET' && url.pathname === '/health') {
        return send(res, 200, { ok: true, service: 'vrooma-server' });
      }

      if (req.method === 'POST' && url.pathname === '/auth/register') {
        return handleRegister(req, res);
      }

      if (req.method === 'POST' && url.pathname === '/auth/login') {
        return handleLogin(req, res);
      }

      if (req.method === 'GET' && url.pathname === '/auth/me') {
        return handleMe(req, res);
      }

      if (req.method === 'DELETE' && url.pathname === '/auth/account') {
        return handleDeleteAccount(req, res);
      }

      if (req.method === 'GET' && url.pathname === '/posts') {
        return handleListPosts(req, res);
      }

      if (req.method === 'POST' && url.pathname === '/posts') {
        return handleCreatePost(req, res);
      }

      const postDeleteMatch = url.pathname.match(/^\/posts\/([0-9a-f-]+)$/);
      if (req.method === 'DELETE' && postDeleteMatch) {
        return handleDeletePost(req, res, postDeleteMatch[1]);
      }

      if (req.method === 'GET' && url.pathname === '/clubs') {
        return handleListClubs(req, res);
      }

      if (req.method === 'POST' && url.pathname === '/clubs') {
        return handleCreateClub(req, res);
      }

      const clubJoinMatch = url.pathname.match(/^\/clubs\/([0-9a-f-]+)\/join$/);
      if (req.method === 'POST' && clubJoinMatch) {
        return handleJoinClub(req, res, clubJoinMatch[1]);
      }

      const clubLeaveMatch = url.pathname.match(/^\/clubs\/([0-9a-f-]+)\/leave$/);
      if (req.method === 'DELETE' && clubLeaveMatch) {
        return handleLeaveClub(req, res, clubLeaveMatch[1]);
      }

      return send(res, 404, { error: 'Not found' });
    } catch (error) {
      console.error(error);
      return send(res, 500, { error: 'Server error' });
    }
  })
  .listen(port, () => {
    console.log(`Vrooma server listening on :${port}`);
  });

async function handleRegister(req, res) {
  const body = await readJson(req);
  const email = normalizeEmail(body.email);
  const username = sanitizeUsername(body.username);
  const password = String(body.password ?? '');

  if (!email || !username || password.length < 8) {
    return send(res, 400, {
      error: 'E-Mail, Benutzername und Passwort mit mindestens 8 Zeichen sind Pflicht.',
    });
  }

  const existing = await supabaseSelect(
    `/rest/v1/app_users?or=(email.eq.${encodeURIComponent(email)},username.eq.${encodeURIComponent(username)})&select=id&limit=1`,
  );

  if (existing.length > 0) {
    return send(res, 409, { error: 'E-Mail oder Benutzername ist schon vergeben.' });
  }

  const passwordHash = hashPassword(password);
  const [user] = await supabaseInsert('/rest/v1/app_users', {
    email,
    username,
    password_hash: passwordHash,
  });

  return send(res, 201, authResponse(user));
}

async function handleLogin(req, res) {
  const body = await readJson(req);
  const email = normalizeEmail(body.email);
  const password = String(body.password ?? '');

  if (!email || !password) {
    return send(res, 400, { error: 'E-Mail und Passwort sind Pflicht.' });
  }

  const users = await supabaseSelect(
    `/rest/v1/app_users?email=eq.${encodeURIComponent(email)}&select=id,email,username,password_hash,created_at&limit=1`,
  );
  const user = users[0];

  if (!user || !verifyPassword(password, user.password_hash)) {
    return send(res, 401, { error: 'E-Mail oder Passwort falsch.' });
  }

  return send(res, 200, authResponse(user));
}

async function handleMe(req, res) {
  const session = authenticate(req);
  if (!session) return send(res, 401, { error: 'Nicht eingeloggt.' });

  const users = await supabaseSelect(
    `/rest/v1/app_users?id=eq.${encodeURIComponent(session.sub)}&select=id,email,username,created_at&limit=1`,
  );

  if (!users[0]) return send(res, 401, { error: 'Account existiert nicht mehr.' });

  return send(res, 200, { user: publicUser(users[0]) });
}

async function handleDeleteAccount(req, res) {
  const session = authenticate(req);
  if (!session) return send(res, 401, { error: 'Nicht eingeloggt.' });

  await supabaseDelete(`/rest/v1/app_users?id=eq.${encodeURIComponent(session.sub)}`);
  return send(res, 200, { ok: true });
}

async function handleListPosts(req, res) {
  const session = authenticate(req);
  if (!session) return send(res, 401, { error: 'Nicht eingeloggt.' });

  const posts = await supabaseSelect(
    '/rest/v1/app_posts?select=id,user_id,brand,model,location,description,created_at&order=created_at.desc&limit=100',
  );
  const userIds = unique(posts.map((post) => post.user_id));
  const postIds = unique(posts.map((post) => post.id));
  const users = userIds.length === 0
    ? []
    : await supabaseSelect(`/rest/v1/app_users?id=in.(${userIds.join(',')})&select=id,username`);
  const media = postIds.length === 0
    ? []
    : await supabaseSelect(
        `/rest/v1/app_post_media?post_id=in.(${postIds.join(',')})&select=post_id,storage_path,media_type,sort_order&order=sort_order.asc`,
      );

  const usersById = new Map(users.map((user) => [user.id, user]));
  const mediaByPostId = groupBy(media, 'post_id');

  return send(res, 200, {
    posts: posts.map((post) => publicPost(post, usersById.get(post.user_id), mediaByPostId.get(post.id) ?? [])),
  });
}

async function handleCreatePost(req, res) {
  const session = authenticate(req);
  if (!session) return send(res, 401, { error: 'Nicht eingeloggt.' });

  const body = await readJson(req);
  const brand = cleanText(body.brand, 80);
  const model = cleanText(body.model, 80);
  const location = cleanText(body.location, 120);
  const description = cleanText(body.description, 500);
  const media = Array.isArray(body.media) ? body.media.slice(0, 8) : [];

  if (!brand || !model || !location || media.length === 0) {
    return send(res, 400, { error: 'Marke, Modell, Ort und Medien sind Pflicht.' });
  }

  const [post] = await supabaseInsert('/rest/v1/app_posts', {
    user_id: session.sub,
    brand,
    model,
    location,
    description,
  });

  const mediaRows = [];
  for (const [index, item] of media.entries()) {
    const mediaType = item.type === 'video' ? 'video' : 'image';
    const mimeType = cleanText(item.mimeType, 80) || (mediaType === 'video' ? 'video/mp4' : 'image/jpeg');
    const extension = mediaType === 'video' ? 'mp4' : 'jpg';
    const storagePath = `${session.sub}/${post.id}/${index}-${Date.now()}.${extension}`;
    const bytes = Buffer.from(String(item.dataBase64 ?? ''), 'base64');

    if (bytes.length === 0) {
      await supabaseDelete(`/rest/v1/app_posts?id=eq.${encodeURIComponent(post.id)}`);
      return send(res, 400, { error: 'Medium konnte nicht gelesen werden.' });
    }

    await uploadStorageObject(storagePath, bytes, mimeType);
    const [mediaRow] = await supabaseInsert('/rest/v1/app_post_media', {
      post_id: post.id,
      storage_path: storagePath,
      media_type: mediaType,
      sort_order: index,
    });
    mediaRows.push(mediaRow);
  }

  return send(res, 201, {
    post: publicPost(post, { username: session.username }, mediaRows),
  });
}

async function handleDeletePost(req, res, postId) {
  const session = authenticate(req);
  if (!session) return send(res, 401, { error: 'Nicht eingeloggt.' });

  const posts = await supabaseSelect(
    `/rest/v1/app_posts?id=eq.${encodeURIComponent(postId)}&user_id=eq.${encodeURIComponent(session.sub)}&select=id&limit=1`,
  );
  if (!posts[0]) return send(res, 404, { error: 'Post nicht gefunden.' });

  const media = await supabaseSelect(
    `/rest/v1/app_post_media?post_id=eq.${encodeURIComponent(postId)}&select=storage_path`,
  );

  for (const item of media) {
    await deleteStorageObject(item.storage_path);
  }

  await supabaseDelete(`/rest/v1/app_posts?id=eq.${encodeURIComponent(postId)}`);
  return send(res, 200, { ok: true });
}

async function handleListClubs(req, res) {
  const session = authenticate(req);
  if (!session) return send(res, 401, { error: 'Nicht eingeloggt.' });

  const clubs = await supabaseSelect(
    '/rest/v1/app_clubs?select=id,name,description,brand,model,creator_id,created_at&order=created_at.desc&limit=100',
  );
  const userIds = unique([
    ...clubs.map((club) => club.creator_id),
  ]);
  const clubIds = unique(clubs.map((club) => club.id));
  const users = userIds.length === 0
    ? []
    : await supabaseSelect(`/rest/v1/app_users?id=in.(${userIds.join(',')})&select=id,username`);
  const members = clubIds.length === 0
    ? []
    : await supabaseSelect(`/rest/v1/app_club_members?club_id=in.(${clubIds.join(',')})&select=club_id,user_id`);
  const memberUserIds = unique(members.map((member) => member.user_id));
  const memberUsers = memberUserIds.length === 0
    ? []
    : await supabaseSelect(`/rest/v1/app_users?id=in.(${memberUserIds.join(',')})&select=id,username`);

  const creatorsById = new Map(users.map((user) => [user.id, user]));
  const membersByClubId = groupBy(members, 'club_id');
  const memberUsersById = new Map(memberUsers.map((user) => [user.id, user]));

  return send(res, 200, {
    clubs: clubs.map((club) => publicClub(
      club,
      creatorsById.get(club.creator_id),
      membersByClubId.get(club.id) ?? [],
      memberUsersById,
    )),
  });
}

async function handleCreateClub(req, res) {
  const session = authenticate(req);
  if (!session) return send(res, 401, { error: 'Nicht eingeloggt.' });

  const body = await readJson(req);
  const name = cleanText(body.name, 80);
  const description = cleanText(body.description, 300);
  const brand = cleanText(body.brand, 80);
  const model = cleanText(body.model, 80);

  if (!name || !description || !brand || !model) {
    return send(res, 400, { error: 'Club-Name, Beschreibung, Marke und Modell sind Pflicht.' });
  }

  const [club] = await supabaseInsert('/rest/v1/app_clubs', {
    name,
    description,
    brand,
    model,
    creator_id: session.sub,
  });
  await supabaseInsert('/rest/v1/app_club_members', {
    club_id: club.id,
    user_id: session.sub,
  });

  return send(res, 201, {
    club: publicClub(club, { username: session.username }, [{ user_id: session.sub }], new Map([[session.sub, { username: session.username }]])),
  });
}

async function handleJoinClub(req, res, clubId) {
  const session = authenticate(req);
  if (!session) return send(res, 401, { error: 'Nicht eingeloggt.' });

  const existing = await supabaseSelect(
    `/rest/v1/app_club_members?club_id=eq.${encodeURIComponent(clubId)}&user_id=eq.${encodeURIComponent(session.sub)}&select=club_id&limit=1`,
  );
  if (existing[0]) return send(res, 200, { ok: true });

  await supabaseInsert('/rest/v1/app_club_members', {
    club_id: clubId,
    user_id: session.sub,
  });
  return send(res, 200, { ok: true });
}

async function handleLeaveClub(req, res, clubId) {
  const session = authenticate(req);
  if (!session) return send(res, 401, { error: 'Nicht eingeloggt.' });

  await supabaseDelete(
    `/rest/v1/app_club_members?club_id=eq.${encodeURIComponent(clubId)}&user_id=eq.${encodeURIComponent(session.sub)}`,
  );
  return send(res, 200, { ok: true });
}

function authResponse(user) {
  return {
    token: signJwt({
      sub: user.id,
      email: user.email,
      username: user.username,
    }),
    user: publicUser(user),
  };
}

function publicUser(user) {
  return {
    id: user.id,
    email: user.email,
    username: user.username,
    createdAt: user.created_at,
  };
}

function publicPost(post, user, media) {
  return {
    id: post.id,
    brand: post.brand,
    model: post.model,
    location: post.location,
    description: post.description,
    author: user?.username ?? 'unknown',
    timestamp: post.created_at,
    media: media
      .sort((left, right) => left.sort_order - right.sort_order)
      .map((item) => ({
        path: `${supabaseUrl}/storage/v1/object/public/post-media/${item.storage_path}`,
        type: item.media_type,
      })),
  };
}

function publicClub(club, creator, members, memberUsersById) {
  return {
    id: club.id,
    name: club.name,
    description: club.description,
    brand: club.brand,
    model: club.model,
    creator: creator?.username ?? 'unknown',
    members: members
      .map((member) => memberUsersById.get(member.user_id)?.username)
      .filter(Boolean),
  };
}

function hashPassword(password) {
  const salt = randomBytes(16).toString('base64url');
  const hash = scryptSync(password, salt, 64).toString('base64url');
  return `scrypt$${salt}$${hash}`;
}

function verifyPassword(password, storedHash) {
  const [method, salt, hash] = String(storedHash ?? '').split('$');
  if (method !== 'scrypt' || !salt || !hash) return false;

  const expected = Buffer.from(hash, 'base64url');
  const actual = scryptSync(password, salt, 64);

  return expected.length === actual.length && timingSafeEqual(expected, actual);
}

function signJwt(payload) {
  const header = { alg: 'HS256', typ: 'JWT' };
  const expiresAt = Math.floor(Date.now() / 1000) + 60 * 60 * 24 * 30;
  const body = { ...payload, exp: expiresAt };
  const encodedHeader = base64UrlJson(header);
  const encodedBody = base64UrlJson(body);
  const signature = createHmac('sha256', jwtSecret)
    .update(`${encodedHeader}.${encodedBody}`)
    .digest('base64url');

  return `${encodedHeader}.${encodedBody}.${signature}`;
}

function authenticate(req) {
  const header = req.headers.authorization ?? '';
  const token = header.startsWith('Bearer ') ? header.slice(7) : '';
  if (!token) return null;

  const [encodedHeader, encodedBody, signature] = token.split('.');
  if (!encodedHeader || !encodedBody || !signature) return null;

  const expectedSignature = createHmac('sha256', jwtSecret)
    .update(`${encodedHeader}.${encodedBody}`)
    .digest('base64url');

  if (
    signature.length !== expectedSignature.length ||
    !timingSafeEqual(Buffer.from(signature), Buffer.from(expectedSignature))
  ) {
    return null;
  }

  const payload = JSON.parse(Buffer.from(encodedBody, 'base64url').toString('utf8'));
  if (payload.exp && payload.exp < Math.floor(Date.now() / 1000)) return null;

  return payload;
}

async function readJson(req) {
  const chunks = [];
  for await (const chunk of req) chunks.push(chunk);
  if (chunks.length === 0) return {};

  return JSON.parse(Buffer.concat(chunks).toString('utf8'));
}

async function supabaseSelect(path) {
  const response = await fetch(`${supabaseUrl}${path}`, {
    headers: supabaseHeaders(),
  });
  return readSupabaseResponse(response);
}

async function supabaseInsert(path, body) {
  const response = await fetch(`${supabaseUrl}${path}`, {
    method: 'POST',
    headers: {
      ...supabaseHeaders(),
      prefer: 'return=representation',
    },
    body: JSON.stringify(body),
  });
  return readSupabaseResponse(response);
}

async function supabaseDelete(path) {
  const response = await fetch(`${supabaseUrl}${path}`, {
    method: 'DELETE',
    headers: supabaseHeaders(),
  });
  return readSupabaseResponse(response);
}

async function uploadStorageObject(path, bytes, contentType) {
  const response = await fetch(
    `${supabaseUrl}/storage/v1/object/post-media/${path}`,
    {
      method: 'POST',
      headers: {
        apikey: supabaseServiceRoleKey,
        authorization: `Bearer ${supabaseServiceRoleKey}`,
        'content-type': contentType,
        'x-upsert': 'true',
      },
      body: bytes,
    },
  );
  return readSupabaseResponse(response);
}

async function deleteStorageObject(path) {
  const response = await fetch(`${supabaseUrl}/storage/v1/object/post-media/${path}`, {
    method: 'DELETE',
    headers: {
      apikey: supabaseServiceRoleKey,
      authorization: `Bearer ${supabaseServiceRoleKey}`,
    },
  });

  if (response.status === 404) return null;
  return readSupabaseResponse(response);
}

function supabaseHeaders() {
  return {
    ...jsonHeaders,
    apikey: supabaseServiceRoleKey,
    authorization: `Bearer ${supabaseServiceRoleKey}`,
  };
}

async function readSupabaseResponse(response) {
  const text = await response.text();
  const data = text ? JSON.parse(text) : null;

  if (!response.ok) {
    console.error('Supabase error', response.status, data);
    throw new Error('Supabase request failed');
  }

  return data;
}

function send(res, status, body) {
  res.writeHead(status, {
    ...jsonHeaders,
    'access-control-allow-origin': '*',
    'access-control-allow-methods': 'GET,POST,DELETE,OPTIONS',
    'access-control-allow-headers': 'content-type,authorization',
  });
  res.end(body === null ? undefined : JSON.stringify(body));
}

function cleanText(value, maxLength) {
  return String(value ?? '').trim().slice(0, maxLength);
}

function unique(values) {
  return [...new Set(values.filter(Boolean))];
}

function groupBy(values, key) {
  const map = new Map();
  for (const value of values) {
    const groupKey = value[key];
    map.set(groupKey, [...(map.get(groupKey) ?? []), value]);
  }
  return map;
}

function normalizeEmail(email) {
  const value = String(email ?? '').trim().toLowerCase();
  return value.includes('@') ? value : '';
}

function sanitizeUsername(username) {
  return String(username ?? '')
    .trim()
    .replaceAll(/\s+/g, '_')
    .replaceAll(/[^a-zA-Z0-9_.-]/g, '')
    .slice(0, 30);
}

function base64UrlJson(value) {
  return Buffer.from(JSON.stringify(value)).toString('base64url');
}

function mustGetEnv(name) {
  const value = process.env[name];
  if (!value) throw new Error(`Missing environment variable: ${name}`);
  return value;
}
