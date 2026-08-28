# Step 4 荷载重构 — 详细说明与实施指南

**本地路径：** `C:\Users\xirenqiang\Desktop\漂浮式海上风电研究课题`  
**配套脚本：** `Step4_荷载重构模板\matlab\` 与 `python\`  
**前置阅读：** [`六步分析方法详解.md`](六步分析方法详解.md)

---

## 目录

1. [为什么需要 Step 4](#1-为什么需要-step-4)
2. [物理分解：总荷载由哪些部分组成](#2-物理分解总荷载由哪些部分组成)
3. [理论公式与 FFT 算法](#3-理论公式与-fft-算法)
4. [逐步实施流程](#4-逐步实施流程)
5. [WAMIT 面元数据读取](#5-wamit-面元数据读取)
6. [OpenFAST 3.5 时程提取](#6-openfast-35-时程提取)
7. [OrcaFlex 11.4 系泊荷载处理](#7-orcaflex-114-系泊荷载处理)
8. [坐标变换](#8-坐标变换)
9. [各荷载分量详细计算](#9-各荷载分量详细计算)
10. [映射到 FEA 网格](#10-映射到-fea-网格)
11. [全球平衡校核](#11-全球平衡校核)
12. [从单面元到全 hull](#12-从单面元到全-hull)
13. [混凝土半潜式特殊考虑](#13-混凝土半潜式特殊考虑)
14. [对标船舶行业的处理逻辑](#14-对标船舶行业的处理逻辑)
15. [OrcaFlex 11.5+ 升级路径](#15-orcaflex-115-升级路径)
16. [模板脚本使用说明](#16-模板脚本使用说明)
17. [校核清单与常见错误](#17-校核清单与常见错误)
18. [参考文献](#18-参考文献)

---

## 1. 为什么需要 Step 4

### 1.1 问题来源

OpenFAST 3.5 的 **HydroDyn** 模块将平台水动力处理为：

```
波浪 + 平台运动  →  6-DOF 合力/力矩（参考点）  →  刚体平台运动方程
```

这对**全球耦合**（运动、塔底、系泊）是正确的，但结构 FEA 需要的是：

```
湿表面上每块面元/壳单元的 p_i(t)  →  墙板应力、舱壁弯矩、水线疲劳
```

两者之间的缺口就是 **Step 4**。

### 1.2 谁已经算了什么

| 数据 | Step 2 WAMIT | Step 3 OpenFAST | Step 4 要做的事 |
|------|--------------|-----------------|-----------------|
| 面元压力 TF H(ω) | ✅ | ❌ | 读取 |
| 波面 η(t) | ❌ | ✅ | 读取 |
| 平台运动 x_k(t) | ❌ | ✅ | 读取 |
| 分布 p_i(t) | 仅有频域 | ❌ | **FFT 重构** |
| 塔底力 | ❌ | ✅ | 坐标变换 → FEA |
| 系泊张力 | ❌ | OrcaFlex ✅ | CSV → FEA |

### 1.3 什么时候可以省略 Step 4

| 场景 | 可否省略 |
|------|----------|
| 钢桁架半潜，仅杆件设计 | 常可省略（Morison + 合力） |
| 混凝土箱型 hull，墙板/舱壁设计 | **不可省略** |
| OrcaFlex ≥ 11.5 直出 panel 压力 | 可用 OrcaFlex 替代 FFT，但仍需校核 |
| 仅校核塔底弯矩 | 可只用 OpenFAST TwrBs |

---

## 2. 物理分解：总荷载由哪些部分组成

在浮体**固连坐标系（body-fixed）**中，Step 4 需组装：

```
F_external = F_gravity + F_buoyancy + F_tower_base + F_mooring + F_wave_pressure
           ≈ (M_steel + M_ballast) · a_CG                    （全球平衡）
```

**压力场分解：**

```
p_ext,i(t) = p_static,0,i + Δp_static,i(t) + p_diff,i(t) + p_rad,i(t)
p_total    = p_ext  （外表面） + p_int  （舱内壁，符号相反）
```

| 分量 | 物理含义 | 驱动量 | 来源 |
|------|----------|--------|------|
| **p_diff** | 入射波 + 绕射 | η(t) | WAMIT TF × FFT |
| **p_rad** | 辐射（平台运动引起） | x_k(t) | WAMIT TF × FFT |
| **Δp_static** |  heave/roll/pitch 导致浸深变化 | x_k(t) | 运动学公式 |
| **p_int** | 压载水惯性 | a_CG(t) | OpenFAST 加速度 |
| **TwrBs** | 风轮+塔筒传递 | — | OpenFAST 集中力 |
| **T_moor** | 系泊 | — | OrcaFlex 集中力 |

> **切勿重复：** 已在 FEA 中施加的 p_i(t) 积分力，不应再叠加 HydroDyn 6-DOF 合力。

---

## 3. 理论公式与 FFT 算法

### 3.1 线性势流下的面元压力

对每个湿表面面元 i，在频域：

**绕射（含 Froude-Krylov + diffraction，WAMIT 已合并为 diffraction 输出）：**

\[
\tilde{p}_{\text{diff},i}(\omega) = H_{\text{diff},i}(\omega,\beta)\,\tilde{\eta}(\omega)
\]

**辐射（对 6 个刚体模态叠加）：**

\[
\tilde{p}_{\text{rad},i}(\omega) = \sum_{k=1}^{6} H_{\text{rad},i,k}(\omega)\,\tilde{x}_k(\omega)
\]

**时域重构（JOET 2026 采用的方法）：**

\[
p_{\text{diff},i}(t) = \mathcal{F}^{-1}\!\left[\, H_{\text{diff},i}(\omega)\,\mathcal{F}[\eta(t)] \,\right]
\]

\[
p_{\text{rad},i}(t) = \sum_{k=1}^{6} \mathcal{F}^{-1}\!\left[\, H_{\text{rad},i,k}(\omega)\,\mathcal{F}[x_k(t)] \,\right]
\]

\[
p_{\text{wave},i}(t) = p_{\text{diff},i}(t) + p_{\text{rad},i}(t)
\]

其中 \(\mathcal{F}\)、\(\mathcal{F}^{-1}\) 为离散 Fourier 正/逆变换（FFT/IFFT）。

### 3.2 替代算法：脉冲响应（IRF）卷积

WAMIT 自带 **F2T** 工具可将频域输出转为时域脉冲响应：

\[
p_{\text{diff},i}(t) = \int_0^t K_{\text{diff},i}(t-\tau)\,\eta(\tau)\,d\tau
\]

\[
p_{\text{rad},i}(t) = \sum_k \int_0^t K_{\text{rad},i,k}(t-\tau)\,x_k(\tau)\,d\tau
\]

| 方法 | 优点 | 缺点 |
|------|------|------|
| **FFT** | 实现简单，与 JOET 2026 一致 | 需注意频率网格、边界效应 |
| **IRF (F2T)** | 物理直观 | 截断长度、高频收敛需调参 |

本模板采用 **FFT 法**。

### 3.3 WAMIT 无量纲压力 → 有量纲

WAMIT Option 5 输出为**无量纲压力**（见 WAMIT Manual §3.5）：

\[
p\ [\text{Pa}] = p_{nd} \times \rho \times g \times \text{ULEN}
\]

- \(\rho\)：海水密度（通常 1025 kg/m³）  
- \(g\)：9.80665 m/s²  
- **ULEN**：`.gdf` 文件中定义的长度尺度 — **必须与算例一致**

**首次运行必做：** 取单频率、单面元，对比 `frc.out` 格式化输出，确认量纲系数正确。

### 3.4 时变静水压力增量（JOET Eq.7）

平台 heave/roll/pitch 改变浸没深度，在面元 i（重心处，相对 CG 坐标 x, y）：

\[
\Delta p_{\text{static},i}(t) = -\rho g \left( \Delta h(t) + y_i\,\theta_1(t) - x_i\,\theta_2(t) \right)
\]

- \(\Delta h\)：heave 位移  
- \(\theta_1, \theta_2\)：roll, pitch（小角度）  
- 这是在**平衡态静水压力之上**的增量  

### 3.5 舱内压载惯性压力（JOET Eq.6）

压载舱内壁（参考点 \(x_0,y_0,z_0\)）：

\[
p_{\text{int},i}(t) = \rho_b \left[ a_x(t)(x_i-x_0) + a_y(t)(y_i-y_0) + a_z(t)(z_i-z_0) \right]
\]

- \(\rho_b\)：压载水密度  
- \(a_x,a_y,a_z\)：舱体固连系平动加速度（来自 OpenFAST）  
- 角加速度项通常较小，概念设计可忽略  

---

## 4. 逐步实施流程

```
┌──────────────────────────────────────────────────────────────┐
│ 4.0  准备：确认 WAMIT / OpenFAST / OrcaFlex 模型一致          │
└────────────────────────────┬─────────────────────────────────┘
                             ↓
┌──────────────────────────────────────────────────────────────┐
│ 4.1  读取 WAMIT frc.5p → H_diff,i(ω), H_rad,i,k(ω)           │
│      读取 gdf.pnl → 面元中心、面积、法向                       │
└────────────────────────────┬─────────────────────────────────┘
                             ↓
┌──────────────────────────────────────────────────────────────┐
│ 4.2  读取 OpenFAST .out → η(t), x_k(t), a_CG(t), TwrBs*      │
└────────────────────────────┬─────────────────────────────────┘
                             ↓
┌──────────────────────────────────────────────────────────────┐
│ 4.3  截取稳态段（去掉启动段 300 s、尾部 60 s）                 │
└────────────────────────────┬─────────────────────────────────┘
                             ↓
┌──────────────────────────────────────────────────────────────┐
│ 4.4  坐标变换：OpenFAST 全局系 → 浮体固连系                   │
└────────────────────────────┬─────────────────────────────────┘
                             ↓
┌──────────────────────────────────────────────────────────────┐
│ 4.5  FFT 重构：逐面元 p_diff, p_rad → p_wave                 │
│      叠加 Δp_static、 p_int                                   │
└────────────────────────────┬─────────────────────────────────┘
                             ↓
┌──────────────────────────────────────────────────────────────┐
│ 4.6  读取 OrcaFlex fairlead T(t) → 固连系集中力               │
└────────────────────────────┬─────────────────────────────────┘
                             ↓
┌──────────────────────────────────────────────────────────────┐
│ 4.7  映射到 FEA 壳网格（面元 → 单元压力 / 节点力）             │
└────────────────────────────┬─────────────────────────────────┘
                             ↓
┌──────────────────────────────────────────────────────────────┐
│ 4.8  全球平衡校核 → Step 5 FEA                               │
└──────────────────────────────────────────────────────────────┘
```

---

## 5. WAMIT 面元数据读取

### 5.1 运行要求

**config.wam：**

```
INUMOPT5 = 1
```

**frc：** Option 5，六刚体模态。

### 5.2 文件格式（INUMOPT5=1）

**辐射块（每个周期 PER，逐面元 K）：**

```
PER   M   K   Re(p1) Im(p1) Re(p2) Im(p2) ... Re(p6) Im(p6)
```

**绕射块：**

```
PER   BETA   M   K   Re(pD) Im(pD)
```

详见 WAMIT Manual §5.2。

### 5.3 gdf.pnl 格式

```
M  K  XCT  YCT  ZCT  AREA  nx  ny  nz  rxn  ryn  rzn
```

### 5.4 模板函数

| MATLAB | Python |
|--------|--------|
| `read_wamit_5p.m` | `read_wamit_5p.py` |
| `read_wamit_pnl.m` | `read_wamit_pnl.py` |

```matlab
w5  = read_wamit_5p('...\输入数据\wamit\frc.5p');
pnl = read_wamit_pnl('...\输入数据\wamit\gdf.pnl');
```

---

## 6. OpenFAST 3.5 时程提取

### 6.1 必需通道

| 通道 | 符号 | Step 4 用途 |
|------|------|-------------|
| `Wave1Elev` | η(t) | 绕射压力驱动 |
| `PtfmSurge` … `PtfmYaw` | x_k(t) | 辐射压力驱动 |
| `PtfmTAe`, `PtfmTAg` 等 | a(t) | 舱内惯性压力 |
| `TwrBsFxt` … `TwrBsMzt` | 塔底 6 分量 | FEA 集中力 |

### 6.2 .fst 设置要点

- `OutFileFmt` 含 ASCII  
- `TabDelim = True`  
- HydroDyn 模块：波面高程输出开启  
- HydroDyn 使用的 6-DOF 系数 = Step 2 同一 WAMIT 算例  

### 6.3 与 WAMIT 对齐

| 参数 | 必须一致 |
|------|----------|
| DLC / sea state | ✅ |
| 随机种子 | ✅（不规则波） |
| 浪向 β | ✅ |
| 平台质量、CG | ✅ |

### 6.4 模板函数

```matlab
of = read_openfast_out('...\输入数据\openfast\case.out', ...
    {'Time','Wave1Elev','PtfmSurge',...});
eta = of.get('Wave1Elev');
```

---

## 7. OrcaFlex 11.4 系泊荷载处理

### 7.1 为何不进 FFT

系泊是非线性缆-土-链相互作用，**不能用** WAMIT 线性面元 TF 描述。OrcaFlex 在 Step 3 已算好 T(t)，Step 4 只做**导入与坐标变换**。

### 7.2 导出步骤（OrcaFlex 11.4）

1. 打开耦合完成的 `.sim`  
2. Results → 选取各 **Fairlead** 的 **Effective Tension**  
3. Graph → Export → CSV（含 Time 列）  
4. 保存至 `输入数据\orcaflex\fairlead1.csv` 等  

### 7.3 FEA 施加

```matlab
moor = read_orcaflex_fairlead_csv('...\fairlead1.csv', 'Time', 'Tension');
% 按 T(t) 方向（沿链）施加于 fairlead 节点
% 方向随 roll/pitch/yaw 变换（见 §8）
```

### 7.4 与 OpenFAST 耦合时的注意

- 平台运动以**耦合仿真最终输出**为准  
- 不要在 FEA 中同时使用 OrcaFlex 张力和 OpenFAST 简化的 mooring 通道（若 HydroDyn 也算了 mooring，避免重复）  
- **推荐：** 系泊只信 OrcaFlex；OpenFAST HydroDyn 中 mooring 模块与 OrcaFlex 耦合方式按您现有设置，不重复施加  

---

## 8. 坐标变换

OpenFAST 在**惯性全局系**输出力；FEA 荷载常在**浮体固连系**施加。

对每个时间步，由 roll θ₁、pitch θ₂、yaw θ₃ 构造旋转矩阵 R：

**小角度近似（JOET Eq.5）：**

\[
\mathbf{R} \approx \begin{bmatrix}
1 & \theta_3 & -\theta_2 \\
-\theta_3 & 1 & \theta_1 \\
\theta_2 & -\theta_1 & 1
\end{bmatrix}
\]

\[
\mathbf{F}_{\text{body}} = \mathbf{R}\,\mathbf{F}_{\text{global}}
\]

**需变换的量：**

- 塔底力/矩 TwrBs*  
- 系泊 fairlead 力（含方向向量）  
- （若需要）加速度向量用于 p_int  

**面元压力：** 通常在固连系下按面元法向直接施加，无需额外旋转（若 WAMIT 面元在全局系定义，则需将法向随平台转动 — 小变形下常可忽略或按 instant rotation 更新）。

---

## 9. 各荷载分量详细计算

### 9.1 绕射 + 辐射（FFT 核心）

模板核心函数：

```matlab
result = reconstruct_panel_pressure_fft(w5, of, cfg, panel_k);
% result.p_diff  [Pa]
% result.p_rad   [Pa]
% result.p_total [Pa]
% result.time    稳态段时间轴
```

**内部步骤：**

1. 截取 `[t_start, t_end]` 稳态段  
2. `Nfft = 2^nextpow2(N)`  
3. 构建 FFT 频率网格 ω_n = 2πn/(Nfft·Δt)  
4. 将 WAMIT H(ω) 插值到 ω_n（范围外置 0）  
5. `p_diff = IFFT(H_diff .* FFT(eta))`  
6. `p_rad = sum_k IFFT(H_rad,k .* FFT(x_k))`  
7. 乘以 ρg·ULEN  

**数值要点：**

- OpenFAST 采样率 Δt 与 FFT 网格决定最高频率  
- WAMIT 高频端可能不收敛 — 对 H(ω) 高频 cutoff / 平滑  
- 去掉 FFT 首尾 5–10%（spectral leakage）  

### 9.2 时变静水增量

```matlab
dP = hydrostatic_delta_p(cfg, of, pnl, panel_k);
p_ext = result.p_total + dP(steady_mask);
```

### 9.3 舱内压载压力

```matlab
% 概念实现 — 按舱室分别计算
ax = of.get('PtfmTAe');  % 需确认与固连系一致
% p_int = rho_b * (ax*(xi-x0) + ...);
```

### 9.4 塔底荷载

- 来源：OpenFAST `TwrBs*`  
- FEA：RBE2/RBE3 从塔底参考点分配到塔筒顶节点  
- **影响：** 平台 pitch 响应、塔筒弯曲 — 全球与局部均重要  

### 9.5 汇总表

| 荷载 | 类型 | Step 4 方法 | FEA 施加 |
|------|------|-------------|----------|
| p_wave | 分布压力 | FFT | 壳单元外表面 |
| Δp_static | 分布压力 | 运动学 | 叠加外表面 |
| p_int | 分布压力 | 加速度 | 壳单元内表面 |
| TwrBs | 集中力/矩 | OpenFAST 直读 | RBE → 塔顶 |
| T_moor | 集中力 | OrcaFlex CSV | fairlead 节点 |
| 重力/浮力 | dead load | FEA 自带 | 初始步 |

---

## 10. 映射到 FEA 网格

WAMIT 面元网格 ≠ FEA 壳网格，需建立映射：

```
WAMIT panel j: 中心 (x_j,y_j,z_j), 面积 A_j, 法向 n_j, 压力 p_j(t)
        │
        │  最近邻 / 面积加权 / RBE3
        ▼
FEA shell element e: 节点 n1…n4
```

**面元压力 → 节点力：**

\[
\mathbf{F}_n = p_i(t)\, A_i\, \mathbf{n}_i
\]

**常用策略：**

| 策略 | 适用 |
|------|------|
| 最近邻 | 粗网格、初步设计 |
| 面积加权平均 | 生产分析 |
| RBE3（master=面元中心） | ANSYS / Abaqus 通用 |

商业链（Wasim → Sestra）自带映射；自研可用 MATLAB/Python + 最近邻搜索。

---

## 11. 全球平衡校核

**必做质量关卡。** 每个时间步（或抽样）验证：

\[
\sum \mathbf{F}_{\text{tower}} + \sum \mathbf{F}_{\text{mooring}} + \iint_A p\,\mathbf{n}\,dA + \mathbf{F}_{g,buoy} \approx (M_s + M_b)\,\mathbf{a}_{CG}
\]

| 偏差 | 可能原因 |
|------|----------|
| >5% 峰值 | ULEN 错误、FFT 网格、重复计入、坐标符号 |
| 首尾偏差 | FFT 边界效应 — 丢弃首尾段 |
| 低频漂移 | 静水增量漏算 |

JOET 2026 验证结果：稳态段内总和与 OpenFAST 惯性力一致。

---

## 12. 从单面元到全 hull

### 12.1 批量循环

```matlab
panel_list = unique(w5.diff.K);
P = zeros(numel(result.time), numel(panel_list));
for ip = 1:numel(panel_list)
    k = panel_list(ip);
    r = reconstruct_panel_pressure_fft(w5, of, cfg, k);
    dP = hydrostatic_delta_p(cfg, of, pnl, k);
    P(:, ip) = r.p_total + dP(mask);
end
save('...\输出结果\panel_pressure.mat', 'P', 'panel_list', 'result');
```

### 12.2 计算量控制

全 hull × 全时间步 × 非线性混凝土 FEA 计算量巨大。推荐：

1. **Critical time screening**：对关键面元 p(t) rainflow，选 10–20 峰值时刻做 ULS FEA  
2. **稳态段**：去掉 OpenFAST 前 300 s  
3. **Response Reconstruction**（IOWTC 2025）：预计算单位压力下的 stress TF， fatigue 阶段不必逐步 FEA  

---

## 13. 混凝土半潜式特殊考虑

### 13.1 为何必须用分布压力

| 设计内容 | 合力够吗 | 分布压力 |
|----------|----------|----------|
| 全球运动、塔底 | ✅ | 不必 |
| 杆件（若有钢撑） | ⚠️ Morison | 可选 |
| **外墙/舱壁板厚** | ❌ | **必须** |
| **水线区 fatigue** | ❌ | **必须** |
| **预应力开裂区** | ❌ | **必须** |
| 压载舱内外压差 | ❌ | **必须** |

### 13.2 最新研究共识（2024–2026）

- JOET 2026、SINTEF/DNV Wasim-Sestra 链：**面元压力 → 壳 FEA** 是混凝土 substructure ULS/SLS 主流  
- OpenFAST 合力 **不能** 替代壳体 stress field  
- OrcaFlex ≥11.5 直出 panel 后可与 WAMIT FFT **交叉验证**  

---

## 14. 对标船舶行业的处理逻辑

```
船舶                          混凝土半潜式 FOWT
──────────────────────────────────────────────────
全球总纵强度（弯矩）           Step 3 OpenFAST 合力 + 塔底
局部 plate 设计压力            Step 4 面元压力 / 规范等效压力
液舱 load case                 压载舱内外压 + p_int
direct calculation / FSI       新概念或极端局部才上 CFD-FSI
```

**结论：** 与船体设计一样，采用 **「全球合力 + 局部分布压力」** 两层体系；混凝土 FOWT 的「局部」比重远高于钢桁架半潜。

---

## 15. OrcaFlex 11.5+ 升级路径

| 版本 | 面板压力 | 建议 |
|------|----------|------|
| **11.4**（当前） | ❌ | WAMIT FFT Step 4 |
| **≥11.5** | ✅ 可导出 | 直出 p_i(t) → FEA；FFT 作验证 |

升级后工作流：

```
OrcaFlex panel p(t) ──→ FEA
WAMIT + OpenFAST FFT ──→ 对比差异（目标 <5–10%）
```

一致后可简化 Step 4，但 **塔底、舱内压力、静水增量** 仍可能在 FEA 端单独处理。

---

## 16. 模板脚本使用说明

### 16.1 目录

```
Step4_荷载重构模板\
├── matlab\
│   ├── config_example.m          ← Windows 路径已预填
│   ├── read_wamit_5p.m
│   ├── read_wamit_pnl.m
│   ├── read_openfast_out.m
│   ├── reconstruct_panel_pressure_fft.m
│   ├── load_helpers_orcaflex_hydrostatic.m
│   └── run_single_panel_demo.m
└── python\
    ├── config_example.yaml
    └── （同名 .py 文件）
```

### 16.2 MATLAB 快速运行

```matlab
cd('C:\Users\xirenqiang\Desktop\漂浮式海上风电研究课题\Step4_荷载重构模板\matlab')
edit config_example.m
run_single_panel_demo
```

### 16.3 Python 快速运行

```cmd
cd C:\Users\xirenqiang\Desktop\漂浮式海上风电研究课题\Step4_荷载重构模板\python
pip install -r requirements.txt
python run_single_panel_demo.py
```

### 16.4 config 主要参数

| 参数 | 含义 |
|------|------|
| `ulen` | WAMIT 长度尺度，与 .gdf 一致 |
| `panel_k` | 待重构面元编号 |
| `wave_beta` | 浪向 [deg] |
| `drop_start_s` | 去掉启动段 [s] |
| `drop_end_s` | 去掉尾部 [s] |

---

## 17. 校核清单与常见错误

### 17.1 校核清单

- [ ] WAMIT `INUMOPT5=1`，`frc.5p` 可解析  
- [ ] OpenFAST 与 WAMIT 质量/CG/吃水/浪向一致  
- [ ] `.out` 含 `Wave1Elev` 与六个 `Ptfm*`  
- [ ] 单面元、单频率：FFT 结果 vs `frc.out`  
- [ ] 压力积分 ∑p_i A_i vs HydroDyn 波浪力（≈5%）  
- [ ] 全球平衡：塔底+系泊+压力 ≈ Ma  
- [ ] 未重复施加 HydroDyn 6-DOF 合力  
- [ ] FFT 使用稳态段，去掉首尾 5–10%  

### 17.2 常见错误

| 错误 | 后果 | 处理 |
|------|------|------|
| 只做 frc.1 不算 frc.5p | 无分布压力 | 重跑 WAMIT Option 5 |
| ULEN 设错 | 压力差 数量级 | 对照 gdf / frc.out |
| 辐射用位移/速度搞混 | 相位错 | 查 WAMIT §3.5 定义 |
| 压力 + 6-DOF 合力双计 | 荷载过大 | 只选一条路径 |
| 忽略 Δp_static | 恢复力错 | 加入 Eq.7 |
| 混凝土 hull 只用 TwrBs | 墙板设计无依据 | 必须 Step 4 |
| OrcaFlex 与 OpenFAST 系泊双计 | 张力过大 | 只信 OrcaFlex |

---

## 18. 参考文献

1. WAMIT User Manual Ch.3–5 — 无量纲化、`.5p`/`.pnl` 格式、F2T  
2. Jeon et al., J. Ocean Eng. Technol. 40(1), 2026 — 半潜 FOWT 时域荷载生成  
3. IEC 61400-3-2 — 浮式风机设计荷载  
4. IOWTC 2025 — Load / Response Reconstruction 效率方法  
5. SINTEF DeepWind 2025 — Wasim/Sestra/ShellDesign 混凝土 substructure 链  

---

*与 [`六步分析方法详解.md`](六步分析方法详解.md) 配套使用 | 脚本见 `Step4_荷载重构模板\`*
