import { createSocket } from 'node:dgram';
import { createHmac, randomBytes, timingSafeEqual } from 'node:crypto';

const port = Number(process.env.EVILFOX_RELAY_PORT ?? 45671);
if (!Number.isInteger(port) || port < 1024 || port > 65535) {
  throw new Error('EVILFOX_RELAY_PORT must be an integer from 1024 to 65535');
}

const joinMagic = Buffer.from('EFR1');
const challengeMagic = Buffer.from('EFC1');
const cookieKey = randomBytes(32);
const rooms = new Map();
const endpoints = new Map();
const clientTimeout = 10_000;
const roomLimit = 2048;
const socket = createSocket('udp4');

function cookie(endpoint, room, session, interval) {
  return createHmac('sha256', cookieKey)
    .update(`${endpoint}/${room}/${session}/${interval}`)
    .digest().subarray(0, 16);
}

function removeClient(client) {
  endpoints.delete(client.endpoint);
  client.room.clients.delete(client.session);
  if (client.room.clients.size === 0) rooms.delete(client.room.id);
}

function prune(now) {
  for (const client of endpoints.values()) {
    if (now - client.joinedAt >= clientTimeout) removeClient(client);
  }
}

function join(message, remote, endpoint, now) {
  const roomId = message.subarray(4, 36).toString('hex');
  const session = message.subarray(36, 44).toString('hex');
  const receivedCookie = message.subarray(44);
  const interval = Math.floor(now / 30_000);
  const current = cookie(endpoint, roomId, session, interval);
  if (!timingSafeEqual(receivedCookie, current) &&
      !timingSafeEqual(receivedCookie, cookie(endpoint, roomId, session, interval - 1))) {
    socket.send(Buffer.concat([challengeMagic, current]), remote.port, remote.address, () => {});
    return;
  }

  const bound = endpoints.get(endpoint);
  if (bound?.room.id === roomId && bound.session === session) {
    bound.joinedAt = now;
    return;
  }

  let room = rooms.get(roomId);
  const previous = room?.clients.get(session);
  if (room && room.clients.size >= 2 && !previous) return;
  if (!room && rooms.size >= roomLimit) return;
  if (bound) removeClient(bound);
  if (previous) removeClient(previous);
  if (!room) room = { id: roomId, clients: new Map() };
  rooms.set(roomId, room);
  const client = {
    endpoint, room, session, address: remote.address, port: remote.port,
    joinedAt: now, budgetAt: now, budget: 160,
  };
  room.clients.set(session, client);
  endpoints.set(endpoint, client);
}

socket.on('message', (message, remote) => {
  const endpoint = `${remote.address}:${remote.port}`;
  const now = Date.now();
  if (message.length === 60 && message.subarray(0, 4).equals(joinMagic)) {
    join(message, remote, endpoint, now);
    return;
  }
  if (message.length !== 41 && message.length !== 681) return;
  const sender = endpoints.get(endpoint);
  if (!sender || now - sender.joinedAt >= clientTimeout ||
      message.subarray(0, 8).toString('hex') !== sender.session) return;

  const elapsed = Math.max(0, now - sender.budgetAt);
  sender.budget = Math.min(160, sender.budget + elapsed * 0.32);
  sender.budgetAt = now;
  if (sender.budget < 1) return;
  sender.budget -= 1;
  for (const peer of sender.room.clients.values()) {
    if (peer !== sender && now - peer.joinedAt < clientTimeout) {
      socket.send(message, peer.port, peer.address, () => {});
    }
  }
});

const timer = setInterval(() => prune(Date.now()), 2000);
timer.unref();
socket.on('error', (error) => {
  console.error(`EvilFox relay: ${error.message}`);
  process.exitCode = 1;
  socket.close();
});
socket.bind(port, '0.0.0.0', () => {
  console.log(`EvilFox relay listening on UDP ${port}`);
});
