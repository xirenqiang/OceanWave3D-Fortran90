# Step 4 荷载重构 — 实施说明（OpenFAST 3.5 + OrcaFlex 11.4）

**本地路径：** `C:\Users\xirenqiang\Desktop\漂浮式海上风电研究课题`

---

## 一、Step 4 在整条链中的位置

您已完成 Step 1–3、5–6；Step 4 是中间缺失的一环：

```
Step 3 输出（OpenFAST）              Step 2 输出（WAMIT）
─────────────────────────           ─────────────────────
η(t)      波面高程                   H_diff,i(ω)  绕射压力 TF
x_k(t)    6-DOF 位移                  H_rad,i,k(ω) 辐射压力 TF
TwrBs*    塔底力/矩                   gdf.pnl      面元几何
OrcaFlex  fairlead T(t)  ← 单独处理，不进 FFT
                │
                ▼
         ┌──────────────────┐
         │  Step 4 本模块    │
         │  FFT 重构 p_i(t)  │
         │  + Δp_static      │
         │  + 舱内压力(可选)  │
         └────────┬─────────┘
                  ▼
            Step 5 FEA
```

---

## 二、WAMIT 运行设置（Step 2 必须补算）

在 `config.wam` 中：

```
INUMOPT5 = 1
```

`frc` 文件启用 **Option 5**，六刚体模态。

**必需输出文件：**

| 文件 | 内容 |
|------|------|
| `frc.5p` | 各面元绕射/辐射压力（复数） |
| `gdf.pnl` | 面元中心坐标、面积、法向 |

建议本地存放：

```
C:\Users\xirenqiang\Desktop\漂浮式海上风电研究课题\输入数据\wamit\
```

---

## 三、OpenFAST 3.5 输出设置（Step 3）

在 `.fst` 的 `OutList` 中加入：

```
Wave1Elev
PtfmSurge, PtfmSway, PtfmHeave, PtfmRoll, PtfmPitch, PtfmYaw
TwrBsFxt, TwrBsFyt, TwrBsFzt, TwrBsMxt, TwrBsMyt, TwrBsMzt
```

- 输出 ASCII：`.out`（`TabDelim = True`）
- HydroDyn 中开启波面高程输出
- **与 WAMIT 同一 DLC、同一种子、同一 sea state**

建议路径：

```
C:\Users\xirenqiang\Desktop\漂浮式海上风电研究课题\输入数据\openfast\case.out
```

---

## 四、OrcaFlex 11.4 — 系泊荷载（不进 FFT）

11.4 **不能**直接输出面元分布压力。系泊按以下方式处理：

1. 在 OrcaFlex Results 导出 fairlead **Effective Tension** → CSV  
2. 用模板 `load_helpers_orcaflex_hydrostatic.m` / `.py` 读取  
3. 按平台 roll/pitch/yaw 变换到 **浮体固连坐标系**  
4. 在 FEA 中施加于 fairlead 节点（集中力，非压力）

建议路径：

```
C:\Users\xirenqiang\Desktop\漂浮式海上风电研究课题\输入数据\orcaflex\fairlead1.csv
```

**升级 OrcaFlex ≥ 11.5 后：** 可导出 panel pressure，与 FFT 结果对比，验证通过后可简化 Step 4。

---

## 五、FFT 重构算法（模板已实现）

### 5.1 绕射 + 辐射

对每个面元编号 `K`：

```matlab
% MATLAB — 见 reconstruct_panel_pressure_fft.m
result = reconstruct_panel_pressure_fft(w5, of, cfg, panel_k);
% result.p_diff, result.p_rad, result.p_total  [Pa]
```

```python
# Python — 见 reconstruct_panel_pressure_fft.py
result = reconstruct_panel_pressure_fft(w5, of, cfg, panel_k)
```

### 5.2 时变静水增量

```matlab
dP = hydrostatic_delta_p(cfg, of, pnl, panel_k);
p_ext = result.p_total + dP(mask);   % mask 与 FFT 截取段一致
```

### 5.3 舱内压载惯性压力（混凝土半潜式建议加入）

\[
p_{\text{int},i} = \rho_b \big[a_x(x_i-x_0) + a_y(y_i-y_0) + a_z(z_i-z_0)\big]
\]

OpenFAST 输出 `PtfmTAe`, `PtfmTAg` 等加速度，施加于压载舱内壁。

### 5.4 塔底与系泊

| 荷载 | 来源 | FEA 施加 |
|------|------|----------|
| 塔底 6 分量 | OpenFAST `TwrBs*` | RBE2 至塔筒顶 |
| 系泊张力 | OrcaFlex CSV | fairlead 节点沿链向 |
| 波浪压力 | Step 4 FFT | 湿表面壳单元 |

**切勿**将压力积分力与 HydroDyn 6-DOF 合力重复施加。

---

## 六、从单面元到全 hull

```matlab
panel_list = unique(w5.diff.K);
for ip = 1:numel(panel_list)
    k = panel_list(ip);
    r = reconstruct_panel_pressure_fft(w5, of, cfg, k);
    % 保存 r.p_total，或映射到最近 FEA 壳单元
end
```

映射方式：WAMIT 面元中心 → FEA 湿表面单元重心（最近邻或面积加权）。

---

## 七、全球平衡校核（必做）

每时间步：

\[
\mathbf{F}_{\text{tower}} + \mathbf{F}_{\text{mooring}} + \iint p\,\mathbf{n}\,dA + \mathbf{F}_{\text{gravity/buoy}} \approx (M_{\text{steel}}+M_{\text{ballast}})\mathbf{a}_{CG}
\]

偏差 >5% 时检查：FFT 频率网格、ULEN 量纲化、坐标变换符号、是否重复计入荷载。

---

## 八、模板文件说明

| 文件 | 功能 |
|------|------|
| `read_wamit_5p.m/.py` | 解析 `INUMOPT5=1` 的 `frc.5p` |
| `read_wamit_pnl.m/.py` | 解析 `gdf.pnl` |
| `read_openfast_out.m/.py` | 解析 OpenFAST 3.x `.out` |
| `reconstruct_panel_pressure_fft.m/.py` | 单面元 FFT 重构 |
| `load_helpers_orcaflex_hydrostatic.m/.py` | OrcaFlex CSV + 静水增量 |
| `run_single_panel_demo.m/.py` | 端到端示例 |
| `config_example.m/.yaml` | **已预填 Windows 本地路径** |

---

## 九、常见问题

**Q：辐射压力用位移还是速度？**  
A：与 WAMIT `INUMOPT5=1` 输出定义一致；模板默认用 OpenFAST 的 `Ptfm*` 位移。若与校核不符，改为速度通道。

**Q：OpenFAST+OrcaFlex 耦合时 motion 以谁为准？**  
A：以耦合仿真输出的平台运动为准，须与 WAMIT 水动力模型一致。

**Q：混凝土壳体是否必须用分布压力？**  
A：墙板/舱壁 **必须**；全球运动与塔底可用合力。

---

*详见同目录 `Step4_荷载重构模板\` 内脚本与 `config_example`。*
