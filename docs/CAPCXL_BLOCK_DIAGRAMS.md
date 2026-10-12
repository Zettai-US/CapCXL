# CapCXL 历史系统框图（2026-10-07）

当前原生内存拓扑见 [README](../README.md) 与 [新数据通路图](diagrams/capcxl-native.svg)。
以下保留 2026-10-07 版本；其中 PF0/SRAM 与 PF1/DDR 的对应关系已被双 DDR 条带取代。

核对日期：2026-10-07。以下按当时工作区的板级 RTL 和根目录 Quartus
工程配置绘制，区分已连接的数据通路与尚未接入板级的独立核心。
图中模块连接表示源码结构，不代表已经完成板卡实测或完整硬件签核。

## 1. 当前板级数据通路

![CapCXL 当前板级数据通路](diagrams/capcxl-system.svg)

[打开矢量图](diagrams/capcxl-system.svg) · [修改图源](diagrams/capcxl-system.dot)

- **物理链路**：一个 CXL Gen5 x16 endpoint，暴露 PF0、PF1 两个功能。
  模块名 `capcxl_g5x8x2_top` 不表示已实现两个独立的 CXL x8 endpoint。
- **PF0 / HDM0**：512-bit AXI 请求进入 `capcxl_hdm_interceptor`，由独立的
  `capability_extension_unit` 返回校验判定；只有通过检查才允许访问片上
  `capcxl_axi_sram`。图中的 CEU 支路承载校验请求与结果，数据载荷仍经拦截器流向 SRAM。
- **PF1 / HDM1**：512-bit AXI 请求进入 `capcxl_sat_interceptor`，由其内部的
  `capcxl_access_control` 检查 Host、区域和权限，再经 `mc_top` channel 1、
  `mc_emif_avmm` 和 `emif_ddr4` 连接板级 DDR4 P1。`mc_top` channel 0 不承载 PF0 流量。
- **拒绝路径**：拦截器向原 AXI 事务返回错误，不向数据后端转发被拒绝的访问。
  图中双向箭头合并表示请求、数据和响应通道，省略逐条 AXI 信号。

**PF0 的当前集成限制**：HDM0 地址端口只有 52 位，拦截器将其补零扩展，
而 legacy CEU 期望的 token 位在地址 `[62:57]`。现有路径缺少可信 capability
传输，不能将图中的条件连接理解为已经打通了 capability 保护的数据访问。
具体约束见本地工作区的 `docs/CAPCXL_PF0_METADATA_CONTRACT.md`。

**DDR 配置依据**：当前 QSF 已选择 `rtl/mc_top/mc_emif_avmm.sv` 和生成的
`emif_ddr4.qip`，并定义 `IA780I=1`。因此本图按实际 EMIF 连接绘制；
README 中仍使用 `mc_emif_avmm_shim.sv` 的旧说明不适用于这一工作区配置。

## 2. 配置、MMIO 与密钥通路

![CapCXL 当前配置与密钥通路](diagrams/capcxl-control.svg)

[打开矢量图](diagrams/capcxl-control.svg) · [修改图源](diagrams/capcxl-control.dot)

| 入口 | 当前连接 | 用途 |
| --- | --- | --- |
| CXL.io / BAR | `u_cxl_io_bridge` → `u_bar_width_adapter` → `u_bar_csr_router` | 将 256-bit BAR AVMM 转为 64-bit CSR 访问，配置 CEU 和 SAT |
| `ip2csr_avmm` | `u_spdm` → `u_spdm_key_cdc` → `u_ceu` | DOE/SPDM 原型派生密钥，并跨时钟域发布 legacy CEU 使用的 6-bit key |
| `ip2cafu_avmm` / CSR0 | `u_cafu_avmm_router` | 保留 Hard-IP 的 CXL Component / HDM 配置接口 |

`u_bar_csr_router` 和 `u_cafu_avmm_router` 是同一个模块的两个实例。
当前顶层中，CEU/SAT 私有 MMIO 接在 **BAR 路由实例**上；Hard-IP CAFU
实例的 CEU/SAT 输出未连接。图中按这一实际连接区分，箭头表示控制访问方向，
省略返回数据及握手线。

密钥通路使用 HMAC-SHA256，但整个 DOE/SPDM 实现仍是原型，不能据此声称
已具备完整的认证会话。实现状态见本地工作区的 `docs/CAPCXL_SIGNOFF_FIXES.txt`。

## 3. CHERI 检查与 FAM 硬件页表遍历核心

![CHERI CEU 独立核心及板级待接入边界](diagrams/capcxl-cheri-ceu.svg)

[打开矢量图](diagrams/capcxl-cheri-ceu.svg) · [修改图源](diagrams/capcxl-cheri-ceu.dot)

蓝色实线框表示已实现的核心逻辑，灰色虚线框表示板级集成仍需提供的模块或后端。
这张图不替代图 1 中正在实例化的 legacy CEU。

1. **接收并锁存上下文**：核心接收 NPA、完整字节数、访问类型、展开的 capability
   字段，以及可信 root、页表/数据 aperture 和 epoch。输入可信性需要由外部集成保证。
2. **先校验 capability**：`capcxl_cheri_check` 检查 tag、sealed、epoch、全部所需权限
   和完整访问区间；失败直接进入错误响应，不产生 PTE 读取。
3. **硬件遍历页表**：`capcxl_fam_page_walker` 使用设备自定义 FAM PTE ABI v1，
   将 NPA 翻译为 FAMA，逐级检查 PTE、权限和地址窗口，并处理响应 ID、错误与超时。
   当前跨叶项请求会报错，不在核心内自动拆分。
4. **提交结果**：遍历完成时再次检查 epoch，输出 `rsp_fama` 或 `rsp_fault` /
   `rsp_reason`。响应背压期间保持结果，`context_quiescent` 仅表示该核心是否空闲。
5. **后续集成**：板级仍需提供可信请求/capability 绑定、受保护元数据后端、
   物理页归属授权与数据访问适配器。核心本身只读取 PTE、输出翻译结果，不发起数据载荷访问。

该核心没有软 CPU。当前也未实现翻译/权限缓存、原生压缩 CHERI 解码或完整的
capability tag 传输语义；这些不能通过框图推定为已完成。
详细接口和管理约束见本地工作区的 `docs/CAPCXL_CHERI_HARDWARE_CEU.md`。

## 源码对应与维护

部分依据文件在绘图时尚未纳入 Git，下表及正文以代码格式注明其本地工作区路径；
这些文件需在后续对应实现提交中发布。

| 图中内容 | 主要依据 |
| --- | --- |
| 板级入口、两条 HDM 通路和控制实例 | [`ia780i_golden_top.v`](../ia780i_golden_top.v)、[`capcxl_g5x8x2_top.sv`](../rtl/capcxl_g5x8x2_top.sv) |
| PF0 拦截、校验与 SRAM | [`capcxl_hdm_interceptor.sv`](../rtl/capcxl_hdm_interceptor.sv)、[`capability_extension_unit.sv`](../rtl/capability_extension_unit.sv)、[`capcxl_axi_sram.sv`](../rtl/capcxl_axi_sram.sv) |
| PF1 SAT 与 DDR 后端 | [`capcxl_sat_interceptor.sv`](../rtl/capcxl_sat_interceptor.sv)、[`capcxl_access_control.sv`](../rtl/capcxl_access_control.sv)、[`mc_emif_avmm.sv`](../rtl/mc_top/mc_emif_avmm.sv)、[`工程 QSF`](../ia780i_golden_top_bbrev1.qsf) |
| MMIO 和密钥发布 | [`capcxl_cafu_avmm_router.sv`](../rtl/capcxl_cafu_avmm_router.sv)、[`capcxl_spdm_engine.sv`](../rtl/capcxl_spdm_engine.sv)、`rtl/capcxl_spdm_key_cdc.sv`（本地工作区） |
| 独立 CHERI / FAM 核心 | `rtl/capcxl_cheri_ceu.sv`、`rtl/capcxl_cheri_check.sv`、`rtl/capcxl_fam_page_walker.sv`（本地工作区） |

图源为 Graphviz DOT，文档直接引用 SVG，无需 Markdown 渲染器支持 Mermaid。
修改图源后，在仓库根目录重新生成：

```bash
for name in capcxl-system capcxl-control capcxl-cheri-ceu; do
  dot -Tsvg "docs/diagrams/$name.dot" -o "docs/diagrams/$name.svg"
done
```

生成环境使用 `Droid Sans Fallback` 中文字体；其他环境可将图源中的 `fontname`
统一替换为可用中文字体。
