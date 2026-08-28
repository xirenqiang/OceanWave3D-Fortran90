# 漂浮式海上风电 — 结构荷载分析工作指南

**建议本地根目录：**

```
C:\Users\xirenqiang\Desktop\漂浮式海上风电研究课题
```

> 说明：Cloud Agent 运行在远程 Linux 环境，**无法直接写入您电脑上的 C 盘路径**。  
> 请将本文件夹整体复制到上述桌面路径（见文末「如何同步到本地」）。

---

## 1. 研究目标（结构专业视角）

从**整机耦合动力学**获得浮体结构设计的接口荷载，用于详细 FEA（强度 / 疲劳 / 预应力混凝土壳体）。

```
整机动力学 (OpenFAST + OrcaFlex)
        ↓
分布水动力 + 系泊 + 塔底荷载
        ↓
壳单元 FEA (ANSYS / Abaqus 等)
```

---

## 2. 软件分工（您当前配置）

| 软件 | 版本 | 作用 |
|------|------|------|
| **WAMIT / AQWA** | — | 频域面元水动力系数、面板压力传递函数 |
| **OpenFAST** | 3.5 | 气动-弹性-水动力-控制耦合；平台运动 η、x_k(t)、塔底力 |
| **OrcaFlex** | 11.4 | 系泊动力学；fairlead 张力（CSV 导出） |
| **OrcaFlex** | ≥11.5 | 可直接导出湿表面分布压力（可替代 FFT 重构） |
| **FEA** | — | 混凝土半潜式壳体详细分析 |

---

## 3. 六步分析流程

| 步骤 | 内容 | 您熟悉程度 |
|------|------|------------|
| **1** | 概念方案、质量/刚度/浮态 | ✓ |
| **2** | WAMIT/AQWA 水动力系数 + **面元压力** (`frc.5p`, `gdf.pnl`) | ✓ |
| **3** | OpenFAST 3.5 + OrcaFlex 11.4 整机时域仿真 | ✓ |
| **4** | **荷载重构**：FFT 将面元 TF + OpenFAST 运动 → p_i(t) | ← 本文件夹重点 |
| **5** | 映射 FEA、强度/疲劳 | ✓ |
| **6** | DLC 包络、认证对齐 IEC 61400-3-2 | ✓ |

---

## 4. 混凝土半潜式：是否需要分布水动力？

**需要。** 主结构为箱型/筒壳时，墙板设计不能只用重心合力：

- 外表面：静水 + 波浪动压（绕射/辐射）
- 内表面：压载水、舱内惯性压力
- 水线区：应力峰值，必须用分布压力或等效设计压力

OpenFAST 合力 → 全球运动、塔底、系泊；  
WAMIT 面元压力 + Step 4 重构 → 壳体 FEA。

---

## 5. Step 4 核心公式（单面元）

**绕射（波面驱动）：**

\[
p_{\text{diff},i}(t) = \mathcal{F}^{-1}\big[ H_{\text{diff},i}(\omega)\cdot\mathcal{F}[\eta(t)] \big]
\]

**辐射（平台 6-DOF 运动驱动）：**

\[
p_{\text{rad},i}(t) = \sum_{k=1}^{6}\mathcal{F}^{-1}\big[ H_{\text{rad},i,k}(\omega)\cdot\mathcal{F}[x_k(t)] \big]
\]

**量纲化（WAMIT 无量纲压力）：**

\[
p\ [\text{Pa}] = p_{nd}\cdot \rho \cdot g \cdot \text{ULEN}
\]

**时变静水增量（JOET 2026 Eq.7）：**

\[
\Delta p = -\rho g\,(\Delta h + y\theta_1 - x\theta_2)
\]

---

## 6. 推荐本地文件夹结构

复制到桌面后建议保持：

```
C:\Users\xirenqiang\Desktop\漂浮式海上风电研究课题\
├── README.md                          ← 本文件
├── Step4_荷载重构说明.md
├── 如何同步到本地.md
├── Step4_荷载重构模板\
│   ├── matlab\                        ← MATLAB 脚本（config 已写 Windows 路径示例）
│   └── python\
├── 输入数据\                          ← 您自行创建，存放算例文件
│   ├── wamit\frc.5p, gdf.pnl
│   ├── openfast\case.out
│   └── orcaflex\fairlead1.csv
└── 参考资料\
    └── 软件选型_AQWA_OrcaFlex_OpenFAST.md
```

---

## 7. 快速开始（MATLAB）

```matlab
cd('C:\Users\xirenqiang\Desktop\漂浮式海上风电研究课题\Step4_荷载重构模板\matlab')
edit config_example.m    % 确认路径
run_single_panel_demo
```

## 8. 快速开始（Python）

```cmd
cd C:\Users\xirenqiang\Desktop\漂浮式海上风电研究课题\Step4_荷载重构模板\python
pip install -r requirements.txt
python run_single_panel_demo.py --config config_example.yaml
```

---

## 9. 校核清单

- [ ] WAMIT `INUMOPT5=1`，OpenFAST 与 WAMIT 质量/CG/吃水一致  
- [ ] `.out` 含 `Wave1Elev` 与六个 `Ptfm*`  
- [ ] 单面元压力与 `frc.out` 单频结果对比  
- [ ] 压力积分力 ≈ HydroDyn 波浪力（5% 以内）  
- [ ] 全球平衡：塔底 + 系泊 + 压力 ≈ Ma  
- [ ] FFT 去掉首尾 5–10% 过渡段  

---

## 10. 参考文献

- WAMIT Manual Ch.5 — `.5p` / `.pnl` 格式  
- JOET 40(1) 2026 — 半潜式 FOWT 时域荷载重构  
- IEC 61400-3-2 — 浮式风机设计荷载  
- Engsig-Karup et al. — OceanWave3D（波浪传播，一般不用于浮体整机荷载链）

---

*生成环境：OceanWave3D 仓库 Cloud Agent | OpenFAST 3.5 + OrcaFlex 11.4 技术路线*
