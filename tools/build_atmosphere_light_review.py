#!/usr/bin/env python3
"""把光照审计的原始报告整理成离线对照页与逐层亮度 CSV，不改动截图。"""

import csv
import hashlib
import json
from pathlib import Path
import struct

PROJECT = Path(__file__).resolve().parents[1]
OUTPUT = PROJECT / "docs/previews/atmosphere_light"
MAPS = {"spirit_stained_forest": "灵染之森", "twisted_vein": "扭曲矿脉",
        "styx_tomb": "冥河墓穴", "bone_tribe": "嚼骨部落"}
PERIODS = {0: ("morning", "清晨"), 1: ("noon", "正午"), 3: ("night", "夜晚")}
SCENES = {"battle": "正式战斗", "event": "事件材质探针", "book": "局内书封与书扣"}
LAYERS = {"enemy_flat_figure": "敌方二维人物", "player_3d_figure": "玩家三维棋子",
          "player_spell_drawer": "我方法术抽屉", "player_resource_drawer": "我方资源抽屉",
          "enemy_spell_drawer": "敌方法术抽屉", "enemy_resource_drawer": "敌方资源抽屉",
          "battle_felt": "战场桌垫", "card_art": "既有卡面",
          "event_tray_floor": "事件托盘底面", "event_ore": "矿石模型",
          "event_lamp": "矿灯模型", "event_glass": "玻璃模型",
          "event_handpaint": "手绘岩石", "book_cover_and_clasp": "局内皮封与铜扣",
          "book_paper_edge": "书页切边"}
CONTROLS = ["player_3d_figure", "player_spell_drawer", "player_resource_drawer",
            "enemy_spell_drawer", "enemy_resource_drawer", "battle_felt", "card_art"]
SOURCES = ["scripts/ui/table_lighting.gd", "scripts/ui/table_atmosphere.gd",
           "scripts/ui/event_decor_view.gd", "scripts/ui/run_collection_book.gd",
           "scripts/ui/book_cover_transition.gd", "scripts/main.gd",
           "shaders/event_decor_paint.gdshader", "shaders/event_decor_glass.gdshader",
           "shaders/event_decor_sparks.gdshader", "shaders/book_stack.gdshader",
           "tools/preview_table_maps.gd", "tools/preview_atmosphere_light.gd",
           "tests/event_decor_editor_test.gd"]


def main():
    report = json.loads((OUTPUT / "light-report.json").read_text())
    switch = json.loads((OUTPUT / "switch-report.json").read_text())
    assert not report["failures"] and switch["status"] == "complete"
    assert report["map_sources"] == report["map_sources_at_end"] == switch["map_sources"]
    expected = {(m, p, s) for m in MAPS for p in PERIODS for s in SCENES}
    assert {(r["map"], r["period"], r["scene"]) for r in report["rows"]} == expected
    captures = []
    for row in report["rows"]:
        prefix = f'{row["map"]}-{PERIODS[row["period"]][0]}-{row["scene"]}'
        for side in ("before", "after"):
            name = f"{prefix}-{side}.png"
            header = (OUTPUT / name).read_bytes()[:24]
            assert header[:8] == b"\x89PNG\r\n\x1a\n" and struct.unpack(">II", header[16:24]) == (1280, 720)
            captures.append(name)
    assert len(captures) == len(set(captures)) == 72
    with (OUTPUT / "brightness.csv").open("w", newline="", encoding="utf-8-sig") as stream:
        writer = csv.writer(stream)
        writer.writerow(["map", "period", "scene", "layer", "before_luma", "after_luma",
                         "delta", "ratio", "x", "y", "width", "height"])
        for row in report["rows"]:
            for key, before in row["before"].items():
                a, b = row["after"][key]["luma"], before["luma"]
                writer.writerow([row["map"], PERIODS[row["period"]][0], row["scene"], key,
                                 b, a, a - b, a / b if b else "", *before["rect"]])
    summary = {"checks": report["checks"], "failures": report["failures"], "captures": len(captures),
               "control_max_absolute_delta": {key: max(abs(r["after"][key]["luma"] - r["before"][key]["luma"])
                   for r in report["rows"] if r["scene"] == "battle") for key in CONTROLS},
               "metric": "Rec.709系数加权的截图sRGB平均值，0到1；不是线性光能。ROI包含背景，事件ROI由模型AABB投影。"}
    (OUTPUT / "brightness-summary.json").write_text(json.dumps(summary, ensure_ascii=False, indent=2) + "\n")
    (OUTPUT / "runtime-sources.json").write_text(json.dumps({
        "captured_utc": switch["captured_utc"], "loaded_map_sources": report["map_sources"],
        "review_build_sources": {name: hashlib.sha256((PROJECT / name).read_bytes()).hexdigest() for name in SOURCES}
    }, ensure_ascii=False, indent=2) + "\n")
    data = json.dumps({"report": report, "maps": MAPS, "periods": PERIODS, "scenes": SCENES,
                       "layers": LAYERS, "controls": CONTROLS}, ensure_ascii=False).replace("</", "<\\/")
    html = """<!doctype html>
<html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>迷宫牌 · 整桌光照对照</title>
<style>
:root{color-scheme:dark;font:15px/1.6 system-ui,sans-serif;background:#11171a;color:#d7e1e2}
body{margin:0 auto;padding:28px;max-width:1800px}h1{font-size:26px;margin:0;color:#f1d7aa}p{max-width:960px;color:#aebec2}
a{color:#b7d8e4}label{display:inline-flex;gap:10px;align-items:center;margin:5px 20px 5px 0}select{padding:9px;background:#202c30;border:1px solid #49616a;border-radius:6px;font:inherit;color:#eef0e8}
.badge{display:inline-block;padding:4px 12px;background:#263d33;color:#b6e6c3;border-radius:20px;margin-top:10px}
.pair{display:grid;grid-template-columns:1fr 1fr;gap:14px;margin-top:20px}figure{margin:0;background:#1c2528;border:1px solid #36474c;border-radius:8px;overflow:hidden}
figure img{display:block;width:100%;height:auto;image-rendering:pixelated}figcaption{padding:10px 14px}.file{display:block;font-size:11px;word-break:break-all;color:#95aab1}
table{width:100%;border-collapse:collapse;margin-top:18px;font-variant-numeric:tabular-nums}th,td{text-align:left;padding:8px 12px;border-bottom:1px solid #344449}th{background:#202c30}td:not(:first-child){font-family:ui-monospace,monospace}.zero{color:#9bc6b3}.changed{color:#e4c596}
.note{font-size:13px}nav{margin:14px 0}nav a{margin-right:20px}.wrap{overflow-x:auto}footer{margin:24px 0;color:#91a4ac;font-size:13px}
@media(max-width:850px){body{padding:16px}.pair{grid-template-columns:1fr}h1{font-size:23px}}
</style>
<h1>迷宫牌 · 整桌光照对照</h1>
<div class="badge" id="status"></div>
<p>同一正式战斗夹具、同一几何与相位，前图只复原本轮改动前的材质和独立书棚灯。后图接入公共环境光、主光、英雄火光。清晨／正午／夜晚均为正常天气，1280×720 原始截图。</p>
<nav><a href="README.md">实现与例外说明</a><a href="brightness.csv">逐层亮度 CSV</a><a href="light-report.json">原始检查与测量</a></nav>
<label>地图<select id="map"></select></label><label>时段<select id="period"></select></label><label>场景<select id="scene"></select></label>
<div class="pair"><figure><a id="beforeLink"><img id="before" alt="修补前的同构画面"></a><figcaption>修补前<span class="file" id="beforeName"></span></figcaption></figure>
<figure><a id="afterLink"><img id="after" alt="修补后的同构画面"></a><figcaption>修补后<span class="file" id="afterName"></span></figcaption></figure></div>
<p class="note">点击图片打开 1× 原图。取样值为截图 sRGB 平均亮度（0–1），不是线性光能；固定取样区或模型投影区包含背景。数值和文字保留原色。事件样本专门放置既有矿石、矿灯、玻璃瓶和岩石，未写入正式布局。</p>
<div class="wrap"><table><thead><tr><th>取样层</th><th>前</th><th>后</th><th>亮度变化</th><th>后／前</th></tr></thead><tbody id="metrics"></tbody></table></div>
<footer>抽屉、玩家三维棋子、桌垫、卡面已由现有路径受光；战斗取样的前后差为 0。物体发光和粒子共用时段门控。局外书仍保留原暖色棚灯。</footer>
<script>const DATA=__DATA__;
const $=id=>document.getElementById(id);
for(const [id,source] of [['map',DATA.maps],['period',DATA.periods],['scene',DATA.scenes]]){
 for(const [value,label] of Object.entries(source)){const o=document.createElement('option');o.value=value;o.textContent=Array.isArray(label)?label[1]:label;$(id).append(o)}
 $(id).addEventListener('change',render);
}
$('map').value='twisted_vein';$('period').value='3';$('scene').value='event';
$('status').textContent=DATA.report.checks+' 项检查 · 0 失败 · 72 张原图';
function render(){const row=DATA.report.rows.find(r=>r.map===$('map').value&&r.period===Number($('period').value)&&r.scene===$('scene').value);
const prefix=row.map+'-'+DATA.periods[row.period][0]+'-'+row.scene;
for(const side of ['before','after']){const name=prefix+'-'+side+'.png';$(side).src=name;$(side+'Link').href=name;$(side+'Link').target='_blank';$(side+'Name').textContent=name}
$('metrics').replaceChildren();for(const [key,before] of Object.entries(row.before)){const b=before.luma,a=row.after[key].luma,d=a-b,tr=document.createElement('tr');
tr.className=Math.abs(d)<1e-9?'zero':'changed';
for(const value of [DATA.layers[key]||key,b.toFixed(4),a.toFixed(4),(d>=0?'+':'')+d.toFixed(4),b?(a/b).toFixed(3):'—']){const td=document.createElement('td');td.textContent=value;tr.append(td)}$('metrics').append(tr)}}render();
</script></html>""".replace("__DATA__", data)
    (OUTPUT / "review.html").write_text(html, encoding="utf-8")
    print(f"光照对照页已生成：{len(captures)} 张原图，{len(report['rows'])} 组，{report['checks']} 检查")


if __name__ == "__main__":
    main()
