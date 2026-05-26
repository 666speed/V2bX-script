# V2bX-script

V2bX 一键安装脚本。

使用前先把 `install.sh` 顶部的 `GITHUB_REPO` 改成你的 V2bX 源码仓库，例如：

```bash
GITHUB_REPO="yourname/V2bX"
```

推送到 GitHub 后可执行：

```bash
wget -N https://raw.githubusercontent.com/yourname/V2bX-script/master/install.sh && bash install.sh
```

也可以不改脚本，临时指定仓库：

```bash
wget -N https://raw.githubusercontent.com/yourname/V2bX-script/master/install.sh && GITHUB_REPO=yourname/V2bX bash install.sh
```
