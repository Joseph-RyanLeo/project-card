extends "res://tests/sentry_carry_input_test.gd"

## 复用双输入流程，改用图标下半部偏心抓取，验证携带中心判定。
func pickup_point(view: Control) -> Vector2:
	return view.get_global_rect().position + view.size * Vector2(0.5, 0.75)
