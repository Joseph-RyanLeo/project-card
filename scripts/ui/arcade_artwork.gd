extends Resource

## 只替换贴纸内页，不影响卡带身份、轮廓、尺寸与存档。空项沿用原稿。
@export var hero_labels: Dictionary[String, Texture2D] = {} # 英雄ID对应的中央标签，原生118×94像素
@export var task_labels: Dictionary[String, Texture2D] = {} # 任务ID对应的中央标签，原生59×64像素
@export var console_label: Texture2D # 主机前面板中央铭牌，原生196×16像素
