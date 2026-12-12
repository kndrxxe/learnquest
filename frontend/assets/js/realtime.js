import { supabase } from './supabase.js';

// Private channel topic: game:<session UUID>.
// The SQL migration authorizes reads for room members and writes for the host only.
export function subscribeToGame(sessionId, onEvent) {
  const channel = supabase.channel(`game:${sessionId}`, {
    config: { private: true, broadcast: { self: false } }
  });
  channel.on('broadcast', { event: '*' }, ({ event, payload }) => onEvent({ event, payload }));
  channel.subscribe();
  return () => supabase.removeChannel(channel);
}

// Call only after the PHP API confirms that the current user is the room host.
// Broadcasts are notifications, not authoritative state; clients must reload state via the API.
export async function broadcastHostEvent(sessionId, event, payload = {}) {
  const channel = supabase.channel(`game:${sessionId}`, {
    config: { private: true, broadcast: { self: false } }
  });
  const state = await new Promise((resolve) => {
    channel.subscribe((status) => {
      if (status === 'SUBSCRIBED') resolve('ok');
      if (status === 'CHANNEL_ERROR' || status === 'TIMED_OUT') resolve('error');
    });
  });
  if (state !== 'ok') throw new Error('Could not join the private game channel');
  const result = await channel.send({ type: 'broadcast', event, payload });
  await supabase.removeChannel(channel);
  if (result !== 'ok') throw new Error('Could not broadcast game event');
}
