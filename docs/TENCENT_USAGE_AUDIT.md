# Tencent TokenHub student quota audit

**Audit date** 2026-12-01 (Asia/Shanghai). The intended reconciliation period is the key’s lifetime from issuance on 2026-10-01 through the audit date. No live usage series was accessible for that period.

| Metric | Evidence |
| --- | --- |
| Student key’s provisioned token quota | 34,000,000 lifetime tokens according to the local issuance record. Current allocation could not be verified. |
| Total consumed and remaining tokens | Unavailable. The issuance record has an allocation, with no live balance or usage counters. |
| Usage by model and key | Unavailable. No authenticated usage listing was accessible. |
| HY-3D requests and credits | One previously recorded accepted request, task `1517414348984696832`. The previous response had no usage fields. Completion, charged credits and other requests could not be verified or reconciled against dashboard records. |
| Image and video requests and credits | Unavailable. No authenticated vision metrics or billing records were accessible. |
| Total request counts and generation credits | Unavailable. The one recorded acceptance is evidence of a submitted request only. No total or credit amount can be inferred. |

The local student quickstart describes a lifetime per-key token allocation and directs readers to response usage and billing records for actual consumption. The local credential JSON stores the allocation and a data-plane credential. Only its field structure, issuance date and non-secret quota values were inspected for this report. Tokens and generation credits are separate units. The issuance file’s currency estimate is neither a balance nor verified spending.

`thcli` was absent from PATH and the checked local executable locations. Its help, authentication status, key inventory, usage ranking, trends and endpoints could therefore not be queried. The TokenHub console redirected to Tencent sign-in in the available web session. No account was authenticated, and no data-plane credential was used for management access. No tools were installed and no generation or paid operations were invoked.

Tencent documents language-model rankings and separate vision usage trends for image, video and 3D. Account access is needed to retrieve the actual figures. [Tencent usage statistics](https://cloud.tencent.com/document/product/1823/130088) · [Tencent CLI guide](https://cloud.tencent.cn/document/product/1823/138217)
