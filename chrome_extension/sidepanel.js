const $ = (selector) => document.querySelector(selector);

let state = null;
let currentPage = null;
let editingResumeId = null;
let editingPromptId = null;

async function send(type, payload = {}) {
  const response = await chrome.runtime.sendMessage({ type, ...payload });
  if (!response?.ok) throw new Error(response?.error || '操作失败');
  return response.data;
}

function setStatus(selector, message, kind = '') {
  const element = $(selector);
  element.textContent = message;
  element.className = `helper-text ${kind}`.trim();
}

function showToast(message, kind = '') {
  const toast = $('#toast');
  toast.textContent = message;
  toast.className = `toast is-visible ${kind}`.trim();
  window.clearTimeout(showToast.timer);
  showToast.timer = window.setTimeout(() => { toast.className = 'toast'; }, 2400);
}

function showView(viewName) {
  document.querySelectorAll('.tab').forEach((tab) => {
    tab.classList.toggle('is-active', tab.dataset.view === viewName);
  });
  document.querySelectorAll('.view').forEach((view) => {
    view.classList.toggle('is-active', view.id === `view-${viewName}`);
  });
}

function renderSelectOptions() {
  const resumeSelect = $('#generate-resume');
  resumeSelect.replaceChildren();
  if (!state.resumes.length) {
    const option = new Option('请先上传简历', '');
    resumeSelect.add(option);
  } else {
    state.resumes.forEach((resume) => resumeSelect.add(new Option(resume.name, resume.id)));
    resumeSelect.value = state.activeResumeId || state.resumes[0].id;
  }

  const promptSelect = $('#generate-prompt');
  promptSelect.replaceChildren();
  state.prompts.forEach((prompt) => promptSelect.add(new Option(prompt.name, prompt.id)));
  if (state.prompts.length) promptSelect.value = state.activePromptId || state.prompts[0].id;
}

function createItemRow({ title, subtitle, active, onSelect, onDelete }) {
  const row = document.createElement('div');
  row.className = `item-row ${active ? 'is-selected' : ''}`.trim();
  const button = document.createElement('button');
  button.className = 'item-main';
  button.type = 'button';
  const titleNode = document.createElement('strong');
  titleNode.textContent = title;
  const subtitleNode = document.createElement('span');
  subtitleNode.textContent = subtitle;
  button.append(titleNode, subtitleNode);
  button.addEventListener('click', onSelect);
  row.append(button);
  if (onDelete) {
    const deleteButton = document.createElement('button');
    deleteButton.className = 'icon-button';
    deleteButton.type = 'button';
    deleteButton.title = '删除';
    deleteButton.textContent = '×';
    deleteButton.addEventListener('click', (event) => {
      event.stopPropagation();
      onDelete();
    });
    row.append(deleteButton);
  }
  return row;
}

function renderResumeList() {
  const list = $('#resume-list');
  list.replaceChildren();
  if (!state.resumes.length) {
    const empty = document.createElement('div');
    empty.className = 'empty-state';
    empty.textContent = '还没有简历。上传一份，或直接在编辑框粘贴。';
    list.append(empty);
  }
  state.resumes.forEach((resume) => {
    const row = createItemRow({
      title: resume.name,
      subtitle: `${resume.content.length.toLocaleString()} 字 · ${resume.id === state.activeResumeId ? '当前使用' : '点击切换'}`,
      active: resume.id === editingResumeId,
      onSelect: async () => {
        editingResumeId = resume.id;
        state.activeResumeId = resume.id;
        renderAll();
        try {
          state = await send('SAVE_RESUME', { resume: { ...resume, makeActive: true } });
          renderAll();
        } catch (error) { showToast(error.message, 'is-error'); }
      },
      onDelete: async () => {
        if (!window.confirm(`确定删除“${resume.name}”吗？`)) return;
        try {
          state = await send('DELETE_RESUME', { id: resume.id });
          editingResumeId = state.resumes[0]?.id || null;
          renderAll();
          showToast('简历已删除');
        } catch (error) { showToast(error.message, 'is-error'); }
      }
    });
    list.append(row);
  });
}

function renderResumeEditor() {
  const resume = state.resumes.find((item) => item.id === editingResumeId);
  $('#resume-editor-title').textContent = resume ? '编辑简历' : '新建简历';
  $('#resume-name').value = resume?.name || '';
  $('#resume-content').value = resume?.content || '';
  $('#delete-resume').disabled = !resume;
}

function renderPromptList() {
  const list = $('#prompt-list');
  list.replaceChildren();
  state.prompts.forEach((prompt) => {
    const row = createItemRow({
      title: prompt.name,
      subtitle: `${prompt.builtin ? '内置提示词' : '自定义提示词'} · ${prompt.id === state.activePromptId ? '当前使用' : '点击切换'}`,
      active: prompt.id === editingPromptId,
      onSelect: async () => {
        editingPromptId = prompt.id;
        state.activePromptId = prompt.id;
        renderAll();
        try {
          state = await send('SAVE_PROMPT', { prompt });
          renderAll();
        } catch (error) { showToast(error.message, 'is-error'); }
      },
      onDelete: prompt.builtin ? null : async () => {
        if (!window.confirm(`确定删除“${prompt.name}”吗？`)) return;
        try {
          state = await send('DELETE_PROMPT', { id: prompt.id });
          editingPromptId = state.prompts[0]?.id || null;
          renderAll();
          showToast('提示词已删除');
        } catch (error) { showToast(error.message, 'is-error'); }
      }
    });
    list.append(row);
  });
}

function renderPromptEditor() {
  const prompt = state.prompts.find((item) => item.id === editingPromptId) || state.prompts[0];
  $('#prompt-editor-title').textContent = prompt?.builtin ? '编辑内置提示词' : '编辑提示词';
  $('#prompt-name').value = prompt?.name || '';
  $('#prompt-content').value = prompt?.content || '';
  $('#delete-prompt').disabled = !prompt || prompt.builtin;
}

function renderSettings() {
  $('#base-url').value = state.settings.baseUrl || '';
  $('#api-key').value = state.settings.apiKey || '';
  $('#model').value = state.settings.model || '';
  const configured = Boolean(state.settings.apiKey && state.settings.model);
  $('#header-status').textContent = configured ? '已配置模型' : '待配置模型';
  $('#header-status').classList.toggle('status-ready', configured);
}

function renderPage() {
  $('#page-title').textContent = currentPage?.title || '还没有读取页面';
  $('#page-url').textContent = currentPage?.url || '打开招聘网页后点击“读取当前页面”';
  if (currentPage && $('#page-text').value !== currentPage.text) $('#page-text').value = currentPage.text;
}

function renderHistory() {
  const list = $('#history-list');
  list.replaceChildren();
  if (!state.history.length) {
    const empty = document.createElement('div');
    empty.className = 'empty-state';
    empty.textContent = '生成过的文案会保存在这里。';
    list.append(empty);
    return;
  }
  state.history.forEach((record) => {
    const card = document.createElement('article');
    card.className = 'history-card';
    const header = document.createElement('div');
    header.className = 'history-header';
    const title = document.createElement('strong');
    title.textContent = record.pageTitle || '未命名岗位';
    const date = document.createElement('span');
    date.textContent = new Date(record.createdAt).toLocaleString('zh-CN', { month: 'numeric', day: 'numeric', hour: '2-digit', minute: '2-digit' });
    header.append(title, date);
    card.append(header);
    const meta = document.createElement('p');
    meta.className = 'history-meta';
    meta.textContent = `${record.resumeName} · ${record.promptName}`;
    card.append(meta);
    record.variants.forEach((variant, index) => {
      const variantBox = document.createElement('div');
      variantBox.className = 'history-variant';
      const label = document.createElement('span');
      label.textContent = `方案 ${index + 1}`;
      const textNode = document.createElement('p');
      textNode.textContent = variant;
      const copy = document.createElement('button');
      copy.className = 'text-button';
      copy.textContent = '复制';
      copy.addEventListener('click', () => copyText(variant));
      variantBox.append(label, textNode, copy);
      card.append(variantBox);
    });
    const remove = document.createElement('button');
    remove.className = 'history-remove';
    remove.textContent = '删除记录';
    remove.addEventListener('click', async () => {
      try { state = await send('DELETE_HISTORY', { id: record.id }); renderHistory(); showToast('记录已删除'); }
      catch (error) { showToast(error.message, 'is-error'); }
    });
    card.append(remove);
    list.append(card);
  });
}

function renderAll() {
  if (!state) return;
  if (!editingResumeId && state.resumes.length) editingResumeId = state.activeResumeId || state.resumes[0].id;
  if (!editingPromptId && state.prompts.length) editingPromptId = state.activePromptId || state.prompts[0].id;
  renderSelectOptions();
  renderResumeList();
  renderResumeEditor();
  renderPromptList();
  renderPromptEditor();
  renderSettings();
  renderPage();
  renderHistory();
}

async function readPage() {
  const button = $('#read-page');
  button.disabled = true;
  button.textContent = '读取中…';
  setStatus('#generate-status', '正在读取当前标签页…');
  try {
    currentPage = await send('CAPTURE_PAGE');
    renderPage();
    setStatus('#generate-status', currentPage.usedSelection ? '已读取你选中的文本，可直接生成。' : '已读取页面正文，你可以在文本框中修正后再生成。', 'is-success');
  } catch (error) {
    setStatus('#generate-status', error.message, 'is-error');
  } finally {
    button.disabled = false;
    button.textContent = '读取当前页面';
  }
}

async function generate() {
  const pageText = $('#page-text').value.trim();
  if (!pageText) { setStatus('#generate-status', '请先读取当前页面，或把岗位 JD 粘贴到上方文本框。', 'is-error'); return; }
  currentPage = { ...(currentPage || {}), text: pageText };
  const button = $('#generate');
  button.disabled = true;
  button.classList.add('is-loading');
  setStatus('#generate-status', '模型正在结合岗位和简历生成，两版会尽量保持角度不同…');
  $('#results').replaceChildren();
  try {
    const result = await send('GENERATE_GREETING', {
      page: currentPage,
      resumeId: $('#generate-resume').value,
      promptId: $('#generate-prompt').value,
      extra: $('#extra-requirement').value
    });
    state = await send('GET_STATE');
    renderAll();
    renderResults(result.variants);
    setStatus('#generate-status', `已生成 ${result.variants.length} 个版本，发送前请检查是否完全符合事实。`, 'is-success');
  } catch (error) {
    setStatus('#generate-status', error.message, 'is-error');
  } finally {
    button.disabled = false;
    button.classList.remove('is-loading');
  }
}

function renderResults(variants) {
  const results = $('#results');
  results.replaceChildren();
  variants.forEach((variant, index) => {
    const card = document.createElement('article');
    card.className = 'result-card';
    const top = document.createElement('div');
    top.className = 'result-card-top';
    const label = document.createElement('span');
    label.className = 'result-label';
    label.textContent = `方案 ${index + 1}`;
    const copy = document.createElement('button');
    copy.className = 'button button-ghost';
    copy.textContent = '复制';
    copy.addEventListener('click', () => copyText(variant));
    top.append(label, copy);
    const body = document.createElement('p');
    body.textContent = variant;
    card.append(top, body);
    results.append(card);
  });
}

async function copyText(value) {
  try {
    await navigator.clipboard.writeText(value);
    showToast('已复制到剪贴板', 'is-success');
  } catch (_) {
    const fallback = document.createElement('textarea');
    fallback.value = value;
    fallback.style.position = 'fixed';
    fallback.style.opacity = '0';
    document.body.append(fallback);
    fallback.select();
    document.execCommand('copy');
    fallback.remove();
    showToast('已复制到剪贴板', 'is-success');
  }
}

function selectedResume() {
  return state.resumes.find((resume) => resume.id === editingResumeId);
}

async function saveResumeForm() {
  const name = $('#resume-name').value.trim();
  const content = $('#resume-content').value.trim();
  if (!name || !content) { setStatus('#resume-status', '请填写简历名称和内容。', 'is-error'); return; }
  try {
    state = await send('SAVE_RESUME', { resume: { id: editingResumeId, name, content, makeActive: true } });
    editingResumeId = state.activeResumeId;
    renderAll();
    setStatus('#resume-status', '简历已保存，并设为当前使用。', 'is-success');
  } catch (error) { setStatus('#resume-status', error.message, 'is-error'); }
}

async function savePromptForm() {
  const name = $('#prompt-name').value.trim();
  const content = $('#prompt-content').value.trim();
  if (!name || !content) { setStatus('#prompt-status', '请填写提示词名称和内容。', 'is-error'); return; }
  const existing = state.prompts.find((prompt) => prompt.id === editingPromptId);
  try {
    state = await send('SAVE_PROMPT', { prompt: { id: editingPromptId, name, content, builtin: Boolean(existing?.builtin) } });
    editingPromptId = state.activePromptId;
    renderAll();
    setStatus('#prompt-status', '提示词已保存，并设为当前使用。', 'is-success');
  } catch (error) { setStatus('#prompt-status', error.message, 'is-error'); }
}

async function parseResumeFile(file) {
  const extension = file.name.toLowerCase().split('.').pop();
  if (['txt', 'md', 'markdown'].includes(extension)) return stripBom(await file.text());
  const buffer = await file.arrayBuffer();
  if (extension === 'pdf') return extractPdfText(buffer);
  if (extension === 'docx') return extractDocxText(buffer);
  throw new Error('暂不支持该文件格式');
}

function stripBom(value) {
  return value.replace(/^\uFEFF/, '').replace(/\r\n/g, '\n').trim();
}

function decodePdfLiteral(value) {
  return value.slice(1, -1)
    .replace(/\\([\\()])/g, '$1')
    .replace(/\\n/g, '\n')
    .replace(/\\r/g, '\r')
    .replace(/\\t/g, '\t')
    .replace(/\\([0-7]{1,3})/g, (_, octal) => String.fromCharCode(parseInt(octal, 8)));
}

function extractPdfText(buffer) {
  const raw = new TextDecoder('iso-8859-1').decode(buffer);
  const chunks = raw.match(/\((?:\\.|[^\\()])*\)/g) || [];
  const text = chunks.map(decodePdfLiteral)
    .filter((chunk) => /[\p{L}\p{N}]/u.test(chunk))
    .join(' ')
    .replace(/\s+/g, ' ')
    .trim();
  if (text.length < 20) {
    throw new Error('这个 PDF 可能是扫描图片或字体编码不兼容，请复制简历文字后粘贴到编辑框。');
  }
  return text;
}

function readU16(view, offset) { return view.getUint16(offset, true); }
function readU32(view, offset) { return view.getUint32(offset, true); }

async function extractDocxText(buffer) {
  const view = new DataView(buffer);
  let eocd = -1;
  for (let offset = buffer.byteLength - 22; offset >= Math.max(0, buffer.byteLength - 65557); offset -= 1) {
    if (readU32(view, offset) === 0x06054b50) { eocd = offset; break; }
  }
  if (eocd < 0) throw new Error('DOCX 文件结构无法读取，请改用 TXT 或直接粘贴文字。');
  const entries = readU16(view, eocd + 10);
  const directoryOffset = readU32(view, eocd + 16);
  const decoder = new TextDecoder();
  let xmlBuffer = null;
  let offset = directoryOffset;
  for (let index = 0; index < entries; index += 1) {
    if (readU32(view, offset) !== 0x02014b50) break;
    const method = readU16(view, offset + 10);
    const compressedSize = readU32(view, offset + 20);
    const nameLength = readU16(view, offset + 28);
    const extraLength = readU16(view, offset + 30);
    const commentLength = readU16(view, offset + 32);
    const localOffset = readU32(view, offset + 42);
    const name = decoder.decode(new Uint8Array(buffer, offset + 46, nameLength));
    if (name === 'word/document.xml') {
      const localNameLength = readU16(view, localOffset + 26);
      const localExtraLength = readU16(view, localOffset + 28);
      const start = localOffset + 30 + localNameLength + localExtraLength;
      const compressed = buffer.slice(start, start + compressedSize);
      if (method === 0) xmlBuffer = compressed;
      else if (method === 8) {
        const stream = new Blob([compressed]).stream().pipeThrough(new DecompressionStream('deflate-raw'));
        xmlBuffer = await new Response(stream).arrayBuffer();
      }
      break;
    }
    offset += 46 + nameLength + extraLength + commentLength;
  }
  if (!xmlBuffer) throw new Error('DOCX 中没有找到正文，请改用 TXT 或直接粘贴文字。');
  const xml = decoder.decode(xmlBuffer);
  const document = new DOMParser().parseFromString(xml, 'application/xml');
  const paragraphs = [...document.getElementsByTagNameNS('*', 'p')].map((paragraph) =>
    [...paragraph.getElementsByTagNameNS('*', 't')].map((node) => node.textContent || '').join('')
  ).filter(Boolean);
  const text = paragraphs.join('\n').trim();
  if (text.length < 20) throw new Error('DOCX 正文为空，请检查文件或直接粘贴简历文字。');
  return text;
}

async function importResume(file) {
  try {
    setStatus('#resume-status', `正在解析 ${file.name}…`);
    const content = await parseResumeFile(file);
    state = await send('SAVE_RESUME', {
      resume: { name: file.name.replace(/\.[^.]+$/, ''), content, makeActive: true }
    });
    editingResumeId = state.activeResumeId;
    renderAll();
    setStatus('#resume-status', `已导入“${file.name}”，请检查解析内容。`, 'is-success');
  } catch (error) { setStatus('#resume-status', error.message, 'is-error'); }
}

function knownApiHost(baseUrl) {
  try {
    const origin = new URL(baseUrl).origin;
    return [
      'https://api.deepseek.com', 'https://api.openai.com', 'https://api.minimax.chat',
      'https://api.moonshot.cn', 'https://dashscope.aliyuncs.com', 'https://openrouter.ai',
      'https://api.groq.com', 'http://localhost', 'http://127.0.0.1'
    ].includes(origin);
  } catch (_) { return false; }
}

async function requestApiHostPermission(baseUrl) {
  if (knownApiHost(baseUrl)) return true;
  try {
    const origin = `${new URL(baseUrl).origin}/*`;
    const alreadyGranted = await chrome.permissions.contains({ origins: [origin] });
    if (alreadyGranted) return true;
    return chrome.permissions.request({ origins: [origin] });
  } catch (_) {
    return false;
  }
}

async function saveSettingsForm({ testOnly = false } = {}) {
  const settings = {
    baseUrl: $('#base-url').value.trim(),
    apiKey: $('#api-key').value.trim(),
    model: $('#model').value.trim()
  };
  if (!settings.baseUrl || !settings.apiKey || !settings.model) {
    setStatus('#settings-status', '请完整填写 Base URL、API Key 和模型名称。', 'is-error');
    return;
  }
  const permission = await requestApiHostPermission(settings.baseUrl);
  if (!permission) {
    setStatus('#settings-status', '尚未获得该 Base URL 的网络访问权限，请允许 Chrome 的权限提示后再试。', 'is-error');
    return;
  }
  try {
    state = await send('SAVE_SETTINGS', { settings });
    renderSettings();
    if (testOnly) {
      setStatus('#settings-status', '正在测试连接…');
      await send('TEST_CONNECTION');
      setStatus('#settings-status', '连接成功，可以开始生成。', 'is-success');
    } else {
      setStatus('#settings-status', '设置已保存。', 'is-success');
    }
  } catch (error) { setStatus('#settings-status', error.message, 'is-error'); }
}

function bindEvents() {
  document.querySelectorAll('.tab').forEach((tab) => tab.addEventListener('click', () => showView(tab.dataset.view)));
  $('#read-page').addEventListener('click', readPage);
  $('#generate').addEventListener('click', generate);
  $('#import-resume').addEventListener('click', () => $('#resume-file').click());
  $('#resume-file').addEventListener('change', (event) => {
    const file = event.target.files?.[0];
    if (file) void importResume(file);
    event.target.value = '';
  });
  $('#new-resume').addEventListener('click', () => { editingResumeId = null; renderResumeEditor(); setStatus('#resume-status', '填写后点击保存，新的简历会自动设为当前使用。'); });
  $('#save-resume').addEventListener('click', () => void saveResumeForm());
  $('#delete-resume').addEventListener('click', async () => {
    const resume = selectedResume();
    if (!resume || !window.confirm(`确定删除“${resume.name}”吗？`)) return;
    try { state = await send('DELETE_RESUME', { id: resume.id }); editingResumeId = state.resumes[0]?.id || null; renderAll(); showToast('简历已删除'); }
    catch (error) { showToast(error.message, 'is-error'); }
  });
  $('#new-prompt').addEventListener('click', () => { editingPromptId = null; $('#prompt-name').value = ''; $('#prompt-content').value = ''; $('#prompt-editor-title').textContent = '新建提示词'; setStatus('#prompt-status', '填写后点击保存。'); });
  $('#save-prompt').addEventListener('click', () => void savePromptForm());
  $('#delete-prompt').addEventListener('click', async () => {
    const prompt = state.prompts.find((item) => item.id === editingPromptId);
    if (!prompt || prompt.builtin || !window.confirm(`确定删除“${prompt.name}”吗？`)) return;
    try { state = await send('DELETE_PROMPT', { id: prompt.id }); editingPromptId = state.prompts[0]?.id || null; renderAll(); showToast('提示词已删除'); }
    catch (error) { showToast(error.message, 'is-error'); }
  });
  $('#save-settings').addEventListener('click', () => void saveSettingsForm());
  $('#test-connection').addEventListener('click', () => void saveSettingsForm({ testOnly: true }));
  $('#generate-resume').addEventListener('change', async (event) => {
    state.activeResumeId = event.target.value;
    await send('SAVE_RESUME', { resume: { ...state.resumes.find((item) => item.id === event.target.value), makeActive: true } });
  });
  $('#generate-prompt').addEventListener('change', async (event) => {
    state.activePromptId = event.target.value;
    await send('SAVE_PROMPT', { prompt: state.prompts.find((item) => item.id === event.target.value) });
  });
}

async function init() {
  bindEvents();
  try {
    state = await send('GET_STATE');
    renderAll();
  } catch (error) {
    showToast(error.message, 'is-error');
  }
}

void init();
