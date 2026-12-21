# 资产记录

用来记录个人投资账户的 iOS 应用。每一期按账户填写净资产，人民币和美元按估值汇率折算。

## 打开工程

用 Xcode 打开 `InvestmentLedger.xcodeproj`，选择 iPhone 模拟器后运行。

命令行编译：

```bash
xcodebuild -project InvestmentLedger.xcodeproj -scheme InvestmentLedger -destination 'platform=iOS Simulator,name=iPhone 18 Pro' build
```

如果改了 `project.yml`，可以重新生成工程：

```bash
xcodegen generate
```

## 记录口径

- 银行填余额。
- 券商填包含现金和持仓、扣除融资负债后的账户净值，不填购买力。
- 加密平台填美元净资产，现货、理财、合约不要重复计算。
- 同一账户的多个币种分成多条账户。
- 没有余额时明确填 0。账户没填齐时，总资产不显示，避免把缺失当成零。
- 本期未锁定时，最新汇率会重新折算已录入余额。
- 结账后锁定本期汇率。历史期次继续使用锁定汇率。
- 较上期增减包含出入金和汇率变化，不等于投资收益。

数据只保存在这台设备上。历史页可以把一期记录导出为 CSV。
