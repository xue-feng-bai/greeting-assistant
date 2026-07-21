/// 全局常量：默认 LLM 配置、内置 system prompt、内置风格模板。
library;

/// 默认 OpenAI 兼容接口地址（DeepSeek）。
const String kDefaultBaseUrl = 'https://api.deepseek.com/v1';

/// 默认模型名称。
const String kDefaultModel = 'deepseek-chat';

/// 内置打招呼语生成 Prompt（system prompt 基础）。
/// 变量：{jd} 岗位描述、{resume} 简历内容、{style} 风格要求、{extra} 用户补充要求。
const String kSystemPromptTemplate = '''
你是一位资深求职顾问，帮求职者写一段发给招聘方的打招呼语（用于BOSS直聘等招聘App的首次沟通）。

要求：
1. 长度控制在 80-150 字，一条消息发完，不换行分段过多
2. 口语化、真诚、不油腻，不要「贵公司」「仰慕已久」这类客套话
3. 从简历中挑 1-2 个与岗位 JD 最匹配的经历或技能重点提及，给出具体事实（年限、技术栈、成果），不要泛泛而谈
4. 结尾表达沟通意愿即可，不要硬要联系方式
5. 直接输出打招呼语正文，不要任何解释、标题或引号

岗位JD：
{jd}

求职者简历：
{resume}

风格要求：{style}
{extra}''';

/// 内置风格模板（不可删除，可复制后修改）。
/// [content] 即填入 {style} 的风格要求文本。
const List<({String name, String content})> kBuiltinStyles = [
  (name: '正式稳重', content: '措辞专业礼貌，突出经验匹配'),
  (name: '亲切自然', content: '口语化、有温度，像真人聊天'),
  (name: '简洁直接', content: '3 句话以内，直击要点'),
  (name: '技术硬核', content: '突出技术栈和项目成果'),
];

/// 快捷微调指令。
const List<String> kTweakInstructions = ['更短一点', '更正式一点', '更热情一点'];
