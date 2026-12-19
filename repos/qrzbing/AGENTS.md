# Repository Rules

## Git Worktree 同步与推送

- 在独立 worktree（如 Paseo worktree）中开始修改文件前（包括新会话和跨天继续的会话），必须先执行 `git fetch origin && git rebase origin/main`（或基于最新 `origin/main` 检出），确认工作基线已与远端 `origin/main` 同步后再修改与验证。
- 禁止在旧基线上验证后，仅在推送前 `rebase` 就直接推送。若推送前 `origin/main` 已有新提交，`rebase` 后必须重新执行验证（例如 `./scripts/verify-pkg <pkg>`），确认通过后再执行 `git push origin HEAD:main`。
- 在独立 worktree 中不要尝试检出或修改主工作区已占用的本地 `main` 分支，始终以 `origin/main` 为基准。
