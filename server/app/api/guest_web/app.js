const chat = document.querySelector('#chat');
const status = document.querySelector('#status');
const message = document.querySelector('#message');
const send = document.querySelector('#send');
const invite = location.hash.slice(1);
history.replaceState(null, '', location.pathname);
let token = '';

async function call(path, payload, session = '') {
  const headers = {'Content-Type': 'application/json'};
  if (session) headers['X-Guest-Session'] = session;
  const response = await fetch(`/guest/${path}`, {
    method: 'POST', credentials: 'omit', redirect: 'error',
    headers, body: JSON.stringify(payload),
  });
  const data = await response.json();
  if (!response.ok) {
    const error = new Error(typeof data.detail === 'string' ? data.detail : '暂时无法继续，请重试。');
    error.status = response.status;
    throw error;
  }
  return data;
}

function ready(value) {
  send.disabled = !value;
  message.disabled = !value;
}

function bubble(text, mine) {
  const item = document.createElement('p');
  item.className = mine ? 'mine' : 'assistant';
  item.textContent = `${mine ? '你' : '小同'}：${text}`;
  chat.append(item);
}

async function start() {
  if (!/^[A-Za-z0-9_-]{43}$/.test(invite)) {
    status.textContent = '请从有效的分享链接进入。';
    return;
  }
  try {
    const result = await call('sessions', {invite_token: invite});
    token = result.session_token;
    status.textContent = '邀请有效，可以开始聊天。';
    ready(true);
  } catch (error) {
    status.textContent = error.message;
  }
}

document.querySelector('#composer').addEventListener('submit', async (event) => {
  event.preventDefault();
  const text = message.value.trim();
  if (!token || !text || send.disabled) return;
  ready(false);
  status.textContent = '小同正在回复…';
  try {
    const result = await call('turn', {text}, token);
    bubble(text, true);
    bubble(result.reply_text, false);
    message.value = '';
    status.textContent = '';
  } catch (error) {
    status.textContent = error.message;
    if ([401, 404, 429].includes(error.status)) token = '';
  } finally {
    ready(Boolean(token));
  }
});

start();
