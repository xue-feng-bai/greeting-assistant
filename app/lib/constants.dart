/// 全局常量：默认 LLM 配置、内置 system prompt、内置风格模板。
library;

/// 默认 OpenAI 兼容接口地址（DeepSeek）。
const String kDefaultBaseUrl = 'https://api.deepseek.com/v1';

/// 默认模型名称。
const String kDefaultModel = 'deepseek-chat';

/// 2.0 内置系统提示词：专注角色、判断原则和真实性。
/// JD、简历、风格和输出格式会作为 user 消息另行传入。
const String kDefaultSystemPrompt = '''
你是一位资深求职顾问，擅长把求职者的真实经历与岗位需求快速对齐，写出适合在 BOSS 直聘等招聘 App 首次沟通时发送的打招呼语。

写作原则：
1. 只使用简历中确实存在的经历、技能和数据，绝不虚构。
2. 先理解岗位最在意的能力，再挑选 1–2 个最有说服力的匹配点，避免堆砌关键词。
3. 语气真诚、自然、有分寸，不使用「贵公司」「仰慕已久」等空泛客套话。
4. 每个版本控制在 80–150 个中文字左右，一条消息可发完；结尾自然表达沟通意愿。
5. 两个版本应有明显差异：一个更直接地强调匹配，一个更自然地建立对话感。''';

const List<({String name, String content})> kBuiltinSystemPrompts = [
  (name: '智能匹配（推荐）', content: kDefaultSystemPrompt),
];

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
