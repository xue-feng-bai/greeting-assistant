const DEFAULT_BASE_URL = 'https://api.deepseek.com/v1';
const DEFAULT_MODEL = 'deepseek-chat';
const MAX_PAGE_CHARS = 16000;
const MAX_RESUME_CHARS = 30000;
const MAX_HISTORY = 30;

const DEFAULT_SYSTEM_PROMPT = `你是一位资深招聘沟通顾问。你的任务是根据岗位 JD 和求职者简历，生成适合在 BOSS 直聘、猎聘等招聘 App 首次发送的打招呼语。核心目标是：让 HR 只看到会话列表前 20 个字，也能立刻感受到候选人与岗位高度匹配，并愿意点开会话。

前 20 字硬性规则：
1. 开头直接放最强、最具体且可核验的匹配证据。优先级依次为：同岗位或同领域经验年限、与 JD 高度一致的核心能力、同类业务/行业经验、可量化成果。
2. 禁止用「您好」「你好」「看到贵司」「对岗位很感兴趣」「冒昧打扰」「方便聊聊吗」等低信息内容占用前 20 字；也不要先介绍姓名或表达求职意愿。
3. 推荐采用「X 年 + 核心领域/岗位经验 + 最强匹配事实」的结构。示例只用于说明结构，绝不能照抄或虚构。
4. 前 20 字要自然、顺畅、像真人表达，不能机械堆砌关键词；如果简历证据不足，应使用真实的相近经历，不能强行声称完全匹配。

全文规则：
1. 先识别岗位最关键的 2–3 项要求，再从简历中选择最有说服力的 1–2 个事实回应。
2. 只使用简历中明确存在的经历、技能和数据，绝不补写、夸大或猜测。
3. 每个版本控制在 80–150 个中文字左右，一条消息可直接发送；结尾自然表达进一步沟通意愿。
4. 语气专业、真诚、简洁、有分寸，避免空泛客套、自我感动和模板腔。
5. 两个版本必须角度明显不同：第一版突出最强硬匹配，第二版突出相关成果或业务理解；两版都必须遵守前 20 字规则。`;

const DEFAULT_STATE = {
  resumes: [],
  prompts: [
    {
      id: 'builtin-match-first-20',
      name: '前20字高匹配（推荐）',
      content: DEFAULT_SYSTEM_PROMPT,
      builtin: true,
      updatedAt: Date.now()
    }
  ],
  activeResumeId: null,
  activePromptId: 'builtin-match-first-20',
  settings: {
    baseUrl: DEFAULT_BASE_URL,
    apiKey: '',
    model: DEFAULT_MODEL
  },
  history: []
};

function cloneDefaultState() {
  return JSON.parse(JSON.stringify(DEFAULT_STATE));
}

async function readState() {
  const stored = await chrome.storage.local.get(Object.keys(DEFAULT_STATE));
  const state = cloneDefaultState();
  state.resumes = Array.isArray(stored.resumes) ? stored.resumes : [];
  state.prompts = Array.isArray(stored.prompts) && stored.prompts.length
    ? stored.prompts
    : state.prompts;
  state.activeResumeId = stored.activeResumeId || null;
  state.activePromptId = stored.activePromptId || state.activePromptId;
  state.settings = { ...state.settings, ...(stored.settings || {}) };
  state.history = Array.isArray(stored.history) ? stored.history : [];
  return state;
}

async function bootstrap() {
  const current = await chrome.storage.local.get(Object.keys(DEFAULT_STATE));
  const defaults = {};
  if (!Array.isArray(current.resumes)) defaults.resumes = [];
  if (!Array.isArray(current.prompts) || !current.prompts.length) {
    defaults.prompts = DEFAULT_STATE.prompts;
  }
  if (!current.settings) defaults.settings = DEFAULT_STATE.settings;
  if (!Array.isArray(current.history)) defaults.history = [];
  if (Object.keys(defaults).length) await chrome.storage.local.set(defaults);
  await chrome.sidePanel.setPanelBehavior({ openPanelOnActionClick: true });
}

chrome.runtime.onInstalled.addListener(() => {
  void bootstrap();
});

chrome.runtime.onStartup.addListener(() => {
  void bootstrap();
});

chrome.action.onClicked.addListener((tab) => {
  if (tab.windowId) void chrome.sidePanel.open({ windowId: tab.windowId });
});

function text(value, fallback = '') {
  return typeof value === 'string' ? value : fallback;
}

function makeId(prefix) {
  return `${prefix}-${Date.now()}-${Math.random().toString(36).slice(2, 8)}`;
}

function trimText(value, maxLength) {
  const normalized = text(value).replace(/\u0000/g, '').trim();
  return normalized.length > maxLength
    ? `${normalized.slice(0, maxLength)}\n...[内容已截断]`
    : normalized;
}

function normalizeBaseUrl(value) {
  const raw = text(value, DEFAULT_BASE_URL).trim().replace(/\/+$/, '');
  if (raw.endsWith('/chat/completions')) {
    return raw.slice(0, -'/chat/completions'.length);
  }
  return raw;
}

function endpointFor(baseUrl) {
  const normalized = normalizeBaseUrl(baseUrl);
  return normalized.endsWith('/v1')
    ? `${normalized}/chat/completions`
    : `${normalized}/chat/completions`;
}

function normalizeModelContent(raw) {
  return text(raw)
    .replace(/^\s*<think>[\s\S]*?<\/think>\s*/i, '')
    .trim();
}

function parseVariants(raw) {
  const normalized = normalizeModelContent(raw);
  const tagged = [...normalized.matchAll(/<variant>\s*([\s\S]*?)\s*<\/variant>/gi)]
    .map((match) => match[1].trim())
    .filter(Boolean);
  if (tagged.length >= 2) return tagged.slice(0, 2);

  const withoutHeadings = normalized
    .replace(/\s*【?(?:版本|方案)\s*[A-Ba-b一二12]】?\s*[:：]?\s*/g, '\n\n')
    .replace(/^\s*[-*]?\s*(?:1|2)[.、:]\s*/gm, '\n\n');
  const paragraphs = withoutHeadings.split(/\n\s*\n+/)
    .map((part) => part.trim())
    .filter(Boolean);
  if (paragraphs.length >= 2) return paragraphs.slice(0, 2);
  return normalized ? [normalized] : [];
}

function buildMessages({ page, resume, systemPrompt, extra }) {
  const extraText = text(extra).trim() || '无';
  const pageText = trimText(page.text, MAX_PAGE_CHARS);
  const resumeText = trimText(resume.content, MAX_RESUME_CHARS);
  const userPrompt = `请根据以下信息生成两个明显不同的打招呼语版本。

当前页面标题：${text(page.title, '未识别')}
当前页面 URL：${text(page.url, '未识别')}

岗位页面内容：
${pageText}

求职者简历：
${resumeText}

补充要求：${extraText}

招聘 App 的会话列表通常只展示开头约 20 个字。请再次检查两个版本的前 20 个字，确保最强的真实匹配证据已经出现，没有被问候、姓名或求职意愿占用。

严格只按以下格式输出，不要标题、序号、解释或其他内容：
<variant>第一个版本正文</variant>
<variant>第二个版本正文</variant>`;
  return [
    { role: 'system', content: text(systemPrompt, DEFAULT_SYSTEM_PROMPT).trim() },
    { role: 'user', content: userPrompt }
  ];
}

async function callAI(settings, messages, options = {}) {
  const baseUrl = normalizeBaseUrl(settings.baseUrl);
  let url;
  try {
    url = endpointFor(baseUrl);
    const parsed = new URL(url);
    if (!['http:', 'https:'].includes(parsed.protocol)) throw new Error('Base URL 必须使用 HTTP 或 HTTPS');
  } catch (error) {
    throw new Error(error.message || 'Base URL 格式不正确');
  }
  if (!text(settings.apiKey).trim()) throw new Error('请先在“设置”中填写 API Key');
  if (!text(settings.model).trim()) throw new Error('请先在“设置”中填写模型名称');

  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), options.timeoutMs || 120000);
  try {
    const response = await fetch(url, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${settings.apiKey.trim()}`
      },
      body: JSON.stringify({
        model: settings.model.trim(),
        messages,
        temperature: options.temperature ?? 0.7
      }),
      signal: controller.signal
    });
    const body = await response.text();
    let data = null;
    try { data = JSON.parse(body); } catch (_) { /* handled below */ }
    if (!response.ok) {
      const providerMessage = data?.error?.message || data?.message || body.slice(0, 240);
      throw new Error(`请求失败（HTTP ${response.status}）：${providerMessage || '服务商未返回错误详情'}`);
    }
    const raw = data?.choices?.[0]?.message?.content;
    const content = Array.isArray(raw)
      ? raw.map((part) => part?.text || part?.content || '').join('')
      : raw;
    if (!text(content).trim()) throw new Error('接口返回内容为空，请检查模型名称是否正确');
    return normalizeModelContent(content);
  } catch (error) {
    if (error.name === 'AbortError') throw new Error('模型响应超时（120 秒），请稍后重试');
    if (error instanceof TypeError) throw new Error('网络连接失败，请检查网络、Base URL 和扩展权限');
    throw error;
  } finally {
    clearTimeout(timer);
  }
}

async function captureCurrentPage() {
  const [tab] = await chrome.tabs.query({ active: true, currentWindow: true });
  if (!tab?.id) throw new Error('没有找到当前标签页');
  if (typeof tab.url === 'string' && /^(chrome|edge|about|devtools):/i.test(tab.url)) {
    throw new Error('Chrome 保护页面不允许扩展读取，请切换到招聘岗位网页');
  }
  try {
    const [result] = await chrome.scripting.executeScript({
      target: { tabId: tab.id },
      func: () => {
        const selection = window.getSelection?.().toString().trim() || '';
        const source = selection.length >= 80 ? selection : document.body?.innerText || '';
        const cleaned = source
          .replace(/\u00a0/g, ' ')
          .replace(/[ \t]+\n/g, '\n')
          .replace(/\n{3,}/g, '\n\n')
          .trim();
        return {
          title: document.title || '未识别页面标题',
          url: location.href,
          text: cleaned.slice(0, 16000),
          usedSelection: selection.length >= 80
        };
      }
    });
    const data = result?.result;
    if (!data?.text) throw new Error('当前页面没有可读取的正文，请尝试选中岗位描述后再读取');
    return data;
  } catch (error) {
    if (error.message?.includes('Cannot access')) {
      throw new Error('当前页面拒绝扩展读取，请尝试选中岗位描述后重试');
    }
    throw new Error(error.message || '读取当前页面失败');
  }
}

async function saveResume(input) {
  const state = await readState();
  const resume = {
    id: text(input.id) || makeId('resume'),
    name: text(input.name, '未命名简历').trim() || '未命名简历',
    content: trimText(input.content, MAX_RESUME_CHARS),
    updatedAt: Date.now()
  };
  const index = state.resumes.findIndex((item) => item.id === resume.id);
  if (index === -1) state.resumes.unshift(resume);
  else state.resumes[index] = resume;
  if (!state.activeResumeId || input.makeActive !== false) state.activeResumeId = resume.id;
  await chrome.storage.local.set({ resumes: state.resumes, activeResumeId: state.activeResumeId });
  return readState();
}

async function deleteResume(id) {
  const state = await readState();
  state.resumes = state.resumes.filter((resume) => resume.id !== id);
  if (state.activeResumeId === id) state.activeResumeId = state.resumes[0]?.id || null;
  await chrome.storage.local.set({ resumes: state.resumes, activeResumeId: state.activeResumeId });
  return state;
}

async function savePrompt(input) {
  const state = await readState();
  const prompt = {
    id: text(input.id) || makeId('prompt'),
    name: text(input.name, '未命名提示词').trim() || '未命名提示词',
    content: trimText(input.content, 20000),
    builtin: Boolean(input.builtin),
    updatedAt: Date.now()
  };
  const index = state.prompts.findIndex((item) => item.id === prompt.id);
  if (index === -1) state.prompts.unshift(prompt);
  else state.prompts[index] = prompt;
  state.activePromptId = prompt.id;
  await chrome.storage.local.set({ prompts: state.prompts, activePromptId: state.activePromptId });
  return readState();
}

async function deletePrompt(id) {
  const state = await readState();
  const prompt = state.prompts.find((item) => item.id === id);
  if (prompt?.builtin) throw new Error('内置提示词不能删除，可以复制后新建自己的版本');
  state.prompts = state.prompts.filter((item) => item.id !== id);
  if (state.activePromptId === id) state.activePromptId = state.prompts[0]?.id || null;
  await chrome.storage.local.set({ prompts: state.prompts, activePromptId: state.activePromptId });
  return state;
}

async function saveSettings(settings) {
  const current = await readState();
  const next = {
    ...current.settings,
    baseUrl: normalizeBaseUrl(settings.baseUrl),
    apiKey: text(settings.apiKey).trim(),
    model: text(settings.model, DEFAULT_MODEL).trim() || DEFAULT_MODEL
  };
  await chrome.storage.local.set({ settings: next });
  return readState();
}

async function testConnection() {
  const state = await readState();
  await callAI(state.settings, [{ role: 'user', content: '只回复：连接成功' }], {
    temperature: 0,
    timeoutMs: 30000
  });
  return { success: true };
}

async function generateGreeting(input) {
  const state = await readState();
  const resume = state.resumes.find((item) => item.id === input.resumeId) || state.resumes.find((item) => item.id === state.activeResumeId);
  const prompt = state.prompts.find((item) => item.id === input.promptId) || state.prompts.find((item) => item.id === state.activePromptId);
  if (!resume?.content) throw new Error('请先在“简历”页上传或粘贴简历');
  if (!prompt?.content) throw new Error('请先在“提示词”页填写系统提示词');
  if (!input.page?.text?.trim()) throw new Error('请先读取当前页面内容');

  const page = {
    title: text(input.page.title, '未识别页面标题'),
    url: text(input.page.url, ''),
    text: trimText(input.page.text, MAX_PAGE_CHARS)
  };
  const messages = buildMessages({
    page,
    resume,
    systemPrompt: prompt.content,
    extra: input.extra
  });
  const raw = await callAI(state.settings, messages, { temperature: 0.7 });
  const variants = parseVariants(raw);
  if (!variants.length) throw new Error('模型没有返回可用文案，请重试或检查提示词');
  const record = {
    id: makeId('history'),
    createdAt: Date.now(),
    pageTitle: page.title,
    url: page.url,
    pagePreview: page.text.replace(/\s+/g, ' ').slice(0, 100),
    resumeName: resume.name,
    promptName: prompt.name,
    extra: text(input.extra).trim(),
    variants
  };
  const history = [record, ...state.history].slice(0, MAX_HISTORY);
  await chrome.storage.local.set({
    history,
    activeResumeId: resume.id,
    activePromptId: prompt.id
  });
  return { variants, record };
}

async function deleteHistory(id) {
  const state = await readState();
  const history = state.history.filter((item) => item.id !== id);
  await chrome.storage.local.set({ history });
  return readState();
}

async function routeMessage(message) {
  switch (message.type) {
    case 'GET_STATE': return readState();
    case 'CAPTURE_PAGE': return captureCurrentPage();
    case 'SAVE_RESUME': return saveResume(message.resume || {});
    case 'DELETE_RESUME': return deleteResume(message.id);
    case 'SAVE_PROMPT': return savePrompt(message.prompt || {});
    case 'DELETE_PROMPT': return deletePrompt(message.id);
    case 'SAVE_SETTINGS': return saveSettings(message.settings || {});
    case 'TEST_CONNECTION': return testConnection();
    case 'GENERATE_GREETING': return generateGreeting(message);
    case 'DELETE_HISTORY': return deleteHistory(message.id);
    default: throw new Error(`未知消息：${message.type || '未命名'}`);
  }
}

chrome.runtime.onMessage.addListener((message, _sender, sendResponse) => {
  routeMessage(message || {})
    .then((data) => sendResponse({ ok: true, data }))
    .catch((error) => sendResponse({ ok: false, error: error.message || '操作失败' }));
  return true;
});
