# 漂浮式海上风电 — 结构荷载分析工作指南

**建议本地根目录：**

```
C:\Users\xirenqiang\Desktop\漂浮式海上风电研究课题
```

> Cloud Agent 无法直接写入您电脑的 C 盘。请将本文件夹复制到桌面（见 [`如何同步到本地.md`](如何同步到本地.md)）。

---

## 文档索引（请先读）

| 文档 | 内容 |
|------|------|
| **[六步分析方法详解.md](六步分析方法详解.md)** | Step 1–6 完整流程、输入输出、软件分工、混凝土 vs 钢桁架 |
| **[Step4_荷载重构说明.md](Step4_荷载重构说明.md)** | Step 4 公式、FFT 算法、OrcaFlex/OpenFAST 衔接、FEA 映射、校核 |
| [如何同步到本地.md](如何同步到本地.md) | 复制到 `C:\Users\xirenqiang\Desktop\...` |
| [参考资料/软件选型_AQWA_OrcaFlex_OpenFAST.md](参考资料/软件选型_AQWA_OrcaFlex_OpenFAST.md) | 软件对比 |

---

## 1. 研究目标

从**整机耦合动力学**（OpenFAST 3.5 + OrcaFlex 11.4）获得浮体结构设计荷载，用于混凝土半潜式壳体 FEA。

---

## 2. 软件栈

| 软件 | 版本 | 步骤 |
|------|------|------|
| WAMIT / AQWA | — | Step 2、4 |
| OpenFAST | 3.5 | Step 3、4 驱动 |
| OrcaFlex | 11.4 | Step 3 系泊；≥11.5 可直出 panel 压力 |
| FEA | — | Step 5 |

---

## 3. 六步流程（概要）

```
Step 1  概念方案、质量/刚度/浮态
Step 2  WAMIT 系数 + 面元压力 TF (frc.5p)
Step 3  OpenFAST + OrcaFlex 时域耦合
Step 4  FFT 重构 p_i(t) + 静水/舱内/系泊/塔底  → 详见专篇
Step 5  壳单元 FEA
Step 6  DLC 包络、IEC 61400-3-2
```

**详细说明 → [六步分析方法详解.md](六步分析方法详解.md)**

---

## 4. 本地目录结构

```
C:\Users\xirenqiang\Desktop\漂浮式海上风电研究课题\
├── README.md
├── 六步分析方法详解.md              ← 六步法全文
├── Step4_荷载重构说明.md            ← Step 4 全文
├── 如何同步到本地.md
├── 创建本地文件夹.bat
├── Step4_荷载重构模板\
│   ├── matlab\
│   └── python\
├── 输入数据\
│   ├── wamit\
│   ├── openfast\
│   └── orcaflex\
├── 输出结果\
└── 参考资料\
```

---

## 5. 快速开始

**MATLAB：**

```matlab
cd('C:\Users\xirenqiang\Desktop\漂浮式海上风电研究课题\Step4_荷载重构模板\matlab')
run_single_panel_demo
```

**Python：**

```cmd
cd ...\Step4_荷载重构模板\python
python run_single_panel_demo.py
```

---

## 6. 校核清单（摘要）

- WAMIT `INUMOPT5=1`；OpenFAST 含 `Wave1Elev` + `Ptfm*`
- 单面元压力 vs `frc.out`；全球平衡 ≈ Ma
- 混凝土 hull：**必须** Step 4 分布压力

完整清单 → [Step4_荷载重构说明.md §17](Step4_荷载重构说明.md)

---

*OpenFAST 3.5 + OrcaFlex 11.4 | 2026-08*
