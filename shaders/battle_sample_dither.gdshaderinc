// 复用星砂卡膜的 4×4 阈值次序，整块像素一次显隐。
float battle_sample_threshold(ivec2 index) {
	ivec2 low_bit = index & ivec2(1);
	ivec2 high_bit = (index >> 1) & ivec2(1);
	int inner_rank = 2 * (low_bit.x ^ low_bit.y) + low_bit.y;
	int outer_rank = 2 * (high_bit.x ^ high_bit.y) + high_bit.y;
	return (float(4 * inner_rank + outer_rank) + 0.5) / 16.0;
}
