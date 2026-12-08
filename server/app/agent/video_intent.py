"""视频需求澄清：参数不是主题，问句和取消也不是生成授权。"""
import re


def is_video_request(text: str) -> bool:
    return bool(re.search(r"视频|短片|样片", text) and re.search(r"生成|拍|制作|做|出个|来[个段]|想要|我要", text))


def is_video_non_action(text: str) -> bool:
    return bool(re.search(r"先不|不要(?:了|生成|做|拍)|不想(?:要|做|拍|生成)|不(?:生成|拍|制作|做)|不用|取消|算了|暂停|停止|别(?:再)?[生成拍做]|怎么|如何|为什么|能不能|可以吗|多少钱|收费|价格|支持|什么模型|什么功能|天气|几点|提醒|订票", text))


def video_theme(text: str) -> str:
    theme = re.sub(r"\d+\s*秒|\d+\s*[:：]\s*\d+|(?:480|720|1080)p|4k|横屏|竖屏|有声|无声|静音|不要声音|高清|预览版", "", text, flags=re.I)
    theme = re.sub(r"我想要?|我要|我需要|想要|请|帮我|给我|替我|麻烦|能否|可以|一下|一个|一段|一条|生成|制作|做|拍|来|出个|个|段|条|视频|短片|样片", "", theme)
    return theme.strip(" 的吧呀啊呢吗嘛，。！？?!~～：:、 ")


def is_video_ack(text: str) -> bool:
    return text.strip(" ，。！？?!~～") in {"好", "好的", "行", "可以", "嗯", "继续", "开始", "开始吧", "开始生成", "生成吧", "随便", "都行", "你定"}
