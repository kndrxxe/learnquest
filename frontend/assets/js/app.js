import { supabase } from './supabase.js';
import { api } from './api.js';

const $ = (selector) => document.querySelector(selector);
const status = (message, isError = false) => {
  $('#status').textContent = message;
  $('#status').className = isError ? 'alert alert-danger mt-3' : 'alert alert-info mt-3';
  $('#status').hidden = false;
};

async function refresh() {
  const { data: { session } } = await supabase.auth.getSession();
  $('#auth-panel').hidden = !!session;
  $('#app-panel').hidden = !session;
  if (session) {
    const user = await api('/me');
    $('#user-label').textContent = user.display_name || session.user.email;
    await loadQuizzes();
  }
}

async function loadQuizzes() {
  try {
    const quizzes = await api('/quizzes');
    $('#quiz-list').innerHTML = quizzes.length
      ? quizzes.map(q => `<li class="list-group-item d-flex justify-content-between"><span>${escapeHtml(q.title)}</span><span class="badge text-bg-secondary">${escapeHtml(q.status)}</span></li>`).join('')
      : '<li class="list-group-item text-secondary">No quizzes yet. Create your first quiz.</li>';
  } catch (error) { status(error.message, true); }
}

function escapeHtml(value) {
  return String(value).replace(/[&<>"']/g, ch => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#039;'}[ch]));
}

$('#login-form').addEventListener('submit', async (event) => {
  event.preventDefault();
  const email = $('#email').value.trim();
  const password = $('#password').value;
  const { error } = await supabase.auth.signInWithPassword({ email, password });
  if (error) return status(error.message, true);
  status('Signed in successfully.');
  await refresh();
});

$('#signup-form').addEventListener('submit', async (event) => {
  event.preventDefault();
  const email = $('#signup-email').value.trim();
  const password = $('#signup-password').value;
  const display_name = $('#display-name').value.trim();
  const { error } = await supabase.auth.signUp({ email, password, options: { data: { display_name, role: 'student' } } });
  if (error) return status(error.message, true);
  status('Account created. Check your email if email confirmation is enabled.');
});

$('#logout').addEventListener('click', async () => {
  await supabase.auth.signOut();
  await refresh();
});

$('#create-quiz').addEventListener('submit', async (event) => {
  event.preventDefault();
  try {
    await api('/quizzes', { method: 'POST', body: JSON.stringify({ title: $('#quiz-title').value, description: $('#quiz-description').value }) });
    $('#create-quiz').reset();
    status('Quiz draft created.');
    await loadQuizzes();
  } catch (error) { status(error.message, true); }
});

$('#join-game').addEventListener('submit', async (event) => {
  event.preventDefault();
  try {
    const joined = await api('/games/join', { method: 'POST', body: JSON.stringify({ pin: $('#game-pin').value, display_name: $('#game-name').value }) });
    status(`Joined game room ${joined.session_id}. Realtime lobby UI is the next implementation milestone.`);
  } catch (error) { status(error.message, true); }
});

supabase.auth.onAuthStateChange(() => { refresh().catch(error => status(error.message, true)); });
refresh().catch(error => status(error.message, true));
