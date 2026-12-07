# Plan of Action and Milestones

Rocky Linux 10.2 | CIS RHEL 10 Benchmark Level 2 - Server
(`xccdf_org.ssgproject.content_profile_cis`) | SCAP Security Guide 0.1.82

Six findings were prioritized out of 211 failures in the baseline scan.
Prioritization weighed benchmark severity, whether the finding was remotely
reachable, and whether it was fixable inside a configuration baseline. The full
assessment is in
[Compliance Baseline Assessment and Configuration Hardening](https://medium.com/@dhosburg/compliance-baseline-assessment-and-configuration-hardening-26713c782dde).

**Content severity** is the severity the benchmark assigns the rule. **Assessed
risk** is the independent judgment of risk on this host, which is recorded
separately because the two are not the same thing: a rule can carry a high
content severity and present low risk on a particular system, and the reverse.

---

## Findings

| ID       | Weakness                                                  | Rule                                        | Content severity | Assessed risk | Baseline | 800-53r5 controls                                           | Families   |
| -------- | --------------------------------------------------------- | ------------------------------------------- | ---------------- | ------------- | -------- | ----------------------------------------------------------- | ---------- |
| POAM-001 | SSH permits authentication with empty passwords           | `sshd_disable_empty_passwords`              | high             | high          | fail     | AC-17(a), CM-6(a), CM-7(a), CM-7(b)                         | AC, CM     |
| POAM-002 | Accounts with empty password fields can be used to log in | `no_empty_passwords`                        | high             | high          | fail     | CM-6(a), IA-5(1)(a), IA-5(c)                                | CM, IA     |
| POAM-003 | SSH permits direct root login                             | `sshd_disable_root_login`                   | medium           | high          | fail     | AC-6(2), AC-17(a), CM-6(a), CM-7(a), CM-7(b), IA-2, IA-2(5) | AC, CM, IA |
| POAM-004 | PAM password quality requirements not enforced for root   | `accounts_password_pam_enforce_root`        | medium           | medium        | fail     | CM-6(a), IA-5(1)(a), IA-5(4), IA-5(c)                       | CM, IA     |
| POAM-005 | Modifications to `/etc/shadow` are not audited            | `audit_rules_usergroup_modification_shadow` | medium           | high          | fail     | AC-2(4), AC-6(9), AU-2(d), AU-12(c), CM-6(a)                | AC, AU, CM |
| POAM-006 | No interactive session timeout                            | `accounts_tmout`                            | medium           | low           | fail     | AC-12, AC-2(5), CM-6(a), SC-10                              | AC, CM, SC |

Content severities and control mappings are as published in the scan report for
each rule.

---

## Disposition

| ID       | Remediation                                                                                                                                                                                        | Verified by                                                 | Status                             |
| -------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------- | ---------------------------------- |
| POAM-001 | `PermitEmptyPasswords no` in `/etc/ssh/sshd_config.d/00-hardening.conf`                                                                                                                            | Post-remediation rescan: fail to pass                       | Closed                             |
| POAM-002 | Not remediated. See below.                                                                                                                                                                         | —                                                           | **Open**                           |
| POAM-003 | `PermitRootLogin no` in the drop-in, plus alignment of the directive in the main `sshd_config` so the two files do not disagree                                                                    | Post-remediation rescan: fail to pass                       | Closed                             |
| POAM-004 | `enforce_for_root` in `/etc/security/pwquality.conf`                                                                                                                                               | Post-remediation rescan: fail to pass                       | Closed                             |
| POAM-005 | Audit watch rules deployed to `/etc/audit/rules.d/50-usergroup-modification.rules`, and the `audit-rules` package added to the baseline so that `/etc/audit/rules.d` and `augenrules` exist at all | `auditctl -l` showing five watch rules loaded in the kernel | Closed, **not verified by rescan** |
| POAM-006 | `TMOUT=900` in `/etc/profile.d/tmout.sh`                                                                                                                                                           | Post-remediation rescan: fail to pass                       | Closed                             |

### POAM-002 — open

The first remediation attempt locked accounts whose `/etc/shadow` password
field was empty. The rescan still showed the rule failing, because the rule
does not evaluate `/etc/shadow`. It evaluates whether `nullok` is present on
`pam_unix.so`.

The correct remediation is `authselect enable-feature without-nullok`. It is
deferred rather than applied because `authselect` owns `/etc/pam.d/` on this
platform and a mistake in the authentication stack can lock all accounts out of
the host, including the account needed to undo it. Applying it requires console
access and a tested rollback, neither of which this lab had.

- **Target date:** 01-15-2027
- **Owner:** Deyvid Hosburg

### POAM-005 — closed after the rescan

The audit rules file was being written to a directory that did not exist, and
the handler that reloads the rules was calling a command that was not installed.
Both symptoms had one cause: the `audit-rules` package was absent. It provides
`/etc/audit/rules.d` and `/usr/sbin/augenrules`, and on Rocky 10 it is packaged
separately from `audit`.

This was found after the post-remediation rescan had already been taken, so the
rescan does not show this rule passing. Closure rests on `auditctl -l` showing
the five watch rules loaded in the kernel, which is the stronger evidence in any
case: it confirms the rules are active rather than merely present on disk.

---

## Rules that changed outside the prioritized set

The rescan moved two rules that are not on this POA&M. Both are recorded here so
that the four-rule improvement in the totals is fully accounted for.

| Rule                                           | Change       | Explanation                                                                                                                                                                                                                                                                                              |
| ---------------------------------------------- | ------------ | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `sshd_set_max_auth_tries`                      | fail to pass | Closed by `MaxAuthTries 4` in the SSH drop-in, which was written to satisfy POAM-001 and POAM-003. The baseline closed a control that was never prioritized. This rule carries no 800-53 reference in the benchmark content, making it one concrete instance of the mapping gap described in the report. |
| `file_permissions_unauthorized_world_writable` | pass to fail | A regression. No task in the baseline creates world-writable files, and the cause has not been established. Confirming it requires `find / -xdev -type f -perm -0002`.                                                                                                                                   |

Net effect: five rules closed, one regressed, for the four-rule change from 211
failures to 207.

---

## Scope and limitations

- One host. No fleet, no inventory beyond `localhost`.
- Two of the 211 baseline failures were examined and consciously excluded from
  the baseline's scope rather than prioritized: `aide_check_audit_tools` and
  `partition_for_var_log_audit` are not fixable by a configuration baseline
  (the first belongs to file-integrity monitoring, the second is a
  provisioning-time partitioning decision), and both remain failing.
- The remaining failures were not individually triaged. A production assessment
  would triage all 211.
- 58 of the 211 failures carry no 800-53 reference in the benchmark content and
  so could not be mapped to a control family automatically.
