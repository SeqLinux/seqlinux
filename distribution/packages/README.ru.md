# Пакеты и репозиторий SeqLinux

Здесь подготовлены исходники сборки и публикации **pacman**, без Flatpak.
Ничего не подключается к работающей системе автоматически.

## Что входит

| Пакет | Содержимое |
|---|---|
| `seqshell` | Модульные SeqShell и Seq Lock, Python backend, helpers, user units, проверка сессии, renderer probe, резервная Waybar |
| `seqlinux-branding` | Существующие логотип, обои, тема SDDM, Fastfetch в прежнем формате ноутбука |
| `seqlinux-terminal` | Seq Terminal на Kitty/Bash, Starship, fzf, completion, история, горячие клавиши |
| `seqlinux-keyring` | Только публичный ключ выпуска; собирается после выбора настоящего ключа |

Три компонента имеют общий `pkgver=0.2.1.dev`. Это версия набора пакетов,
не повышение версии дистрибутива: SeqLinux остаётся 0.1.0, SeqShell — 0.2.1-dev.
Для изменения уже выпущенного содержимого повышать `pkgrel`, затем версию.
Текущий подготовленный набор имеет `pkgrel=3`; следующий выпуск этой версии — 4.
В пакетах нет ELF, сборки `-march=native`, чужих домашних каталогов, приватных
ключей, базы учётных записей или автоматической настройки загрузчика.

**До публичного выпуска:** в проекте пока нет общей лицензии. В пакетах стоит
`custom:SeqLinux` с NOTICE, прямо указывающим на необходимость решения владельца.
Это не лицензия, разрешающая распространение: выбрать лицензию кода и проверить
права на artwork до публичной публикации. Не выдавать тестовый ключ QA за ключ проекта.

## 1. Сборка

Работать на Arch/SeqLinux обычным пользователем. Установить инструменты:

```sh
sudo pacman -Syu --needed base-devel python gnupg devtools
python3 distribution/packages/prepare.py work/packages-release-r1
cd work/packages-release-r1
makepkg --verifysource
makepkg --log
```

Компоненты сейчас являются скриптами/ресурсами, а не компилируемыми бинарниками.
Для воспроизводимой среды публичных выпусков использовать отдельную чистую Arch VM
или clean-chroot из devtools. Не собирать на Debian-хосте Proxmox и не использовать
флаги локального CachyOS `-march=native` для будущих нативных пакетов.
Обязательно проверить результат на обычном Arch, не только на машине разработчика.

`payload.tar.gz` — замороженный исходный снимок; его SHA256 находится в PKGBUILD.
`source-manifest.json` описывает происхождение. Исходники PKGBUILD следует хранить
в Git отдельно от готового pacman-репозитория. Не добавлять в Git `work`, `outputs`,
ключи, дампы VM и резервные копии. Создание удалённого Git-репозитория здесь не выполнялось.

## 2. Настоящий ключ выпуска

Создавать на доверенной машине, **не на веб-сервере и не внутри исходного проекта**:

```sh
gpg --full-generate-key
gpg --list-secret-keys --keyid-format long --fingerprint
```

Выбрать ключ с возможностью подписи, защитить парольной фразой. Сохранить offline
резервную копию приватного ключа и сертификат отзыва в безопасном месте.
Здесь и ниже `RELEASE_FPR` заменить на полный fingerprint своего primary key:

```sh
export RELEASE_FPR='REPLACE_WITH_FULL_PRIMARY_KEY_FINGERPRINT'
gpg --armor --export "$RELEASE_FPR" > seqlinux-release.asc
python3 distribution/packages/prepare_keyring.py work/keyring-release-r1 seqlinux-release.asc --fingerprint "$RELEASE_FPR"
cd work/keyring-release-r1
makepkg --log
```

Fingerprint нужно сверить независимо. Экспортировать на сервер только **public** key.
`prepare_keyring.py` отказывается принимать ASCII private-key export и чужой fingerprint.
При ротации ключа заранее выпустить обновление keyring, подписанное старым доверенным
ключом; предусмотреть отзыв. Не удалять старый ключ, пока им подписаны доступные пакеты.

## 3. Подписанный снимок репозитория

Из корня проекта после сборки:

```sh
python3 distribution/packages/publish.py outputs/pacman-release-r1 \
  work/packages-release-r1/*.pkg.tar.zst work/keyring-release-r1/*.pkg.tar.zst \
  --key "$RELEASE_FPR"
```

Скрипт подписывает пакеты, формирует и подписывает базу `seqlinux.db`, экспортирует
публичный ключ и подписывает контрольные суммы всего снимка. Существующий каталог
не перезаписывается. Подписи проверяются на соответствие выбранному fingerprint.
Ключ в скачанном снимке сам по себе **не является доверенным**.

Следующее обновление, с увеличенным pkgrel или pkgver:

```sh
python3 distribution/packages/prepare.py work/packages-release-r2 --pkgrel 4
# Собрать makepkg в новом каталоге, как выше.
python3 distribution/packages/publish.py outputs/pacman-release-r2 \
  work/packages-release-r2/*.pkg.tar.zst work/keyring-release-r1/*.pkg.tar.zst \
  --key "$RELEASE_FPR" --previous outputs/pacman-release-r1
```

**Для всех последующих публикаций передавать `--previous`.** Старые архивы
сохраняются, но текущая база содержит только выбранные новые пакеты. Нельзя менять
байты архива, сохраняя прежнее имя/версию. Скрипт активации дополнительно проверяет
наличие прежних архивов перед переключением канала.

## 4. Публикация на Proxmox

### Отдельный сервер, не сам hypervisor

В интерфейсе Proxmox создать **Unprivileged LXC** из поддерживаемого Debian template:
1 vCPU, 1 GiB RAM, 8–16 GiB диска для начала, отдельный IP, SSH public key.
Не давать контейнеру host mounts, устройства, privileged mode или доступ к VM-дискам.
Для этого веб-сервера nesting не нужен. Альтернатива — небольшая Debian VM.
Снимки Proxmox полезны, но не заменяют отдельную резервную копию repo и ключей.

В консоли **контейнера**, под root (не на Proxmox host):

```sh
apt update
apt install caddy python3 gnupg rsync openssh-server
adduser repo
install -d -o repo -g repo -m 0755 /srv/seqlinux-repo /srv/seqlinux-incoming
install -d -m 0755 /opt/seqlinux-repo /etc/seqlinux-repo
```

Настроить SSH вход `repo` по своему public key; не пересылать пароль/приватный ключ.
Скопировать `server/activate.py` в `/opt/seqlinux-repo/activate.py`, а проверенный
`seqlinux-release.asc` — администратору в `/etc/seqlinux-repo/`.

В контейнере проверить fingerprint и создать **внешний закреплённый keyring**:

```sh
gpg --show-keys --fingerprint /etc/seqlinux-repo/seqlinux-release.asc
gpg --dearmor --output /etc/seqlinux-repo/release.gpg /etc/seqlinux-repo/seqlinux-release.asc
chmod 0644 /etc/seqlinux-repo/release.gpg
```

Keyring и скрипт оставить root-owned. Не брать доверенный ключ автоматически
из нового upload. У контейнера вообще не должно быть приватного ключа подписи.

### Сначала LAN, потом интернет

Без домена можно начать в своей сети: заменить site address в Caddyfile на `:80`.
Клиентский Server тогда будет `http://IP_КОНТЕЙНЕРА/testing`; GPG-проверки остаются
обязательными. HTTP не защищает приватность и от блокировки/повтора старых данных:
для публичного доступа нужен HTTPS.

Для публикации в интернете нужен собственный домен, например `repo.YOUR-DOMAIN`:

1. Направить DNS A/AAAA на публичный адрес. Не создавать AAAA, если IPv6 не работает.
2. Пробросить TCP 80/443 на **IP контейнера**, разрешить в firewall.
3. Не публиковать порт Proxmox 8006. SSH ограничить LAN/VPN.
4. При CGNAT понадобится VPN/reverse proxy или внешний сервер; простого port forwarding недостаточно.
5. В `server/Caddyfile.example` заменить `repo.example.com` своим доменом.
   Перенести содержимое в `/etc/caddy/Caddyfile`, сохранив прежний файл, если он есть.

```sh
caddy validate --config /etc/caddy/Caddyfile --adapter caddyfile
systemctl reload caddy
```

Caddy получает и обновляет HTTPS-сертификат при корректных DNS/доступе к портам.
Не обходить ошибки сертификата через `curl -k` или отключение TLS-проверки pacman.

### Загрузка и активация

На компьютере сборки, заменив `SERVER_IP`:

```sh
rsync -av outputs/pacman-release-r1/ repo@SERVER_IP:/srv/seqlinux-incoming/release-r1/
```

Собирать upload в отдельном имени, не загружать поверх активного канала. После
завершения rsync, в консоли контейнера под администратором:

```sh
runuser -u repo -- python3 /opt/seqlinux-repo/activate.py \
  /srv/seqlinux-incoming/release-r1 release-r1 \
  --keyring /etc/seqlinux-repo/release.gpg --channel testing
```

Проверяются подпись SHA256SUMS закреплённым ключом, все файлы и отсутствие
неожиданных файлов/ссылок. После этого атомарно переключается `/testing`.
Каталог `/releases/release-r1` неизменяемый. Он не публикуется частично.
Не редактировать upload параллельно активации; доступ к SSH ограничить своим ключом.

После проверки клиентом/VM тот же снимок перевести в stable:

```sh
runuser -u repo -- python3 /opt/seqlinux-repo/activate.py \
  /srv/seqlinux-incoming/release-r1 release-r1 \
  --keyring /etc/seqlinux-repo/release.gpg --channel stable
```

Для следующих выпусков новые имена `release-r2` и т. д. Резервировать `/srv/seqlinux-repo`
и `/etc/seqlinux-repo`, следить за диском/HTTPS. Подписи не гарантируют доступность сервера.

## 5. Подключение клиента

Сначала в VM. Скачать public key, сверить fingerprint **по независимому каналу**,
например с владельцем/заранее опубликованным значением:

```sh
curl --fail --location --output seqlinux-release.asc https://repo.YOUR-DOMAIN/stable/seqlinux-release.asc
gpg --show-keys --fingerprint seqlinux-release.asc
sudo pacman-key --add seqlinux-release.asc
sudo pacman-key --lsign-key "$RELEASE_FPR"
```

Создать резервную копию `/etc/pacman.conf`. Добавить отдельную секцию, сохранив
официальные `core`, `extra` и при необходимости `multilib`:

```ini
[seqlinux]
SigLevel = Required TrustedOnly
Server = https://repo.YOUR-DOMAIN/stable
```

Здесь требуются подписи **пакетов и базы**, а не `SigLevel=Never`.
Наши пакеты имеют уникальные имена; не подменять ими libc/pacman/драйверы Arch.

```sh
sudo pacman -Syu seqlinux-keyring seqshell seqlinux-terminal
```

Это полное обновление, не `pacman -Sy package`. Официальные пакеты продолжат
приходить из Arch; наш stable не замораживает зависимости rolling-release Arch.
Никакие CachyOS-репозитории и Flatpak этим набором не добавляются.

### Первое принятие файлов старой ISO-установки

Старый ISO копировал artwork напрямую, без владельца в pacman. Поэтому первое
добавление пакетов может получить `exists in filesystem`. **Не использовать
`--overwrite '*'`.** Скачать три компонента в отдельную папку и проверить подписи:

```sh
# Сначала gpg --import с уже сверенным public key в пользовательский keyring.
# Для КАЖДОГО архива проверить: gpg --verify FILE.pkg.tar.zst.sig FILE.pkg.tar.zst
python3 adopt_legacy.py /path/to/three-components/*.pkg.tar.zst
```

Скрипт делает read-only план. Он принимает только три имени SeqLinux, сохраняет
пакетные файлы других пакетов и отказывается от изменённых/неизвестных файлов.
Если план правильный, в recovery/TTY, не во время обновления или активного lock:

```sh
sudo python3 adopt_legacy.py --apply /path/to/three-components/*.pkg.tar.zst
sudo pacman -Syu seqshell seqlinux-terminal
```

Только байт-в-байт совпадающие **unowned** файлы перемещаются в приватный
`/var/backups/seqlinux/package-adoption-TIMESTAMP`. Если pacman не установил пакеты,
восстановить эти файлы из конкретного backup до перезапуска приложений. Скрипт не
отменяет обновления pacman и не обещает автоматический откат системы.

### Переход SeqShell на обновляемый код

Установка пакета не меняет домашние каталоги. Старые `~/.config/quickshell/seqlinux`
и user units имеют приоритет над системными. Поэтому после установки:

1. Разблокировать экран, закрыть Seq Lock preview. Сохранить работу.
2. Перейти в TTY/терминал и остановить только свою панель:
   `systemctl --user stop seqshell.service seqshell-fallback.service`.
3. Проверить `pgrep -a -u "$(id -u)" -x 'qs|quickshell'`. Не убивать реальную блокировку;
   миграция откажется при любом работающем `qs`.
4. `seqshell-migrate` покажет план. `seqshell-migrate --apply` применит его.
5. В **Seq Desktop** выполнить `seqshell-session start` или заново войти в сеанс.

Код, старые user units и helpers перемещаются в
`~/.local/state/seqlinux/backups/packaging-TIMESTAMP` (0700). Совместимые ссылки
в `~/.local/bin` сохраняют старые бинды. `~/.config/seqlinux/seqshell.ini`, раскладки,
обои и остальные личные настройки не перемещаются. Сервис не включается глобально
и остаётся защищён проверкой Hyprland, чтобы не запускать панель в Plasma.
Для rollback остановить панель, восстановить **конкретные** сохранённые пути из
backup, убрать только созданные миграцией ссылки, выполнить user daemon-reload.
Не удалять резервную копию до проверки входа/блокировки/Plasma.

Системный `adopt_legacy.py` также проверяет старые копии QML и user units в
`/etc/skel`: только точные неизменённые ISO-defaults переносит в тот же backup.
Это нужно, чтобы новые пользователи не получали устаревший код поверх системного
пакета. Отличающиеся или пакетные файлы не удаляются: требуется ручная проверка.

## 6. Терминал

В меню появится **Seq Terminal**, также команда `seq-terminal`. Он запускает
свой профиль поверх личных Kitty/Bash настроек, не заменяя их. Для обычной команды
`kitty` личная конфигурация остаётся прежней. Новые установки ISO получат include
профиля по умолчанию; уже опубликованный ISO этим изменением не пересобран.

- Fastfetch при открытии локального интерактивного терминала; привычная команда
  `neofetch` остаётся доступной (backend — Fastfetch, а не заброшенная реализация).
- Прежний формат Fastfetch и ASCII-logo ноутбука. Личная конфигурация имеет приоритет.
- Starship, Git branch/status, продолжительность долгих команд, цвет ошибки.
- Tab completion, Ctrl+R история, Ctrl+T поиск файла, Alt+C поиск каталога.
- История объединяется между окнами; повторяющиеся команды убираются.
- `mkcd`, `up`, `ll`, `la`, `seq-terminal-help`.
- Ctrl+Shift+T вкладка; Ctrl+Shift+Enter split; Ctrl+Shift+G вывод последней команды;
  Ctrl+Shift+F scrollback; обычные copy/paste и изменение размера шрифта Kitty.
- Никаких сетевых скриптов, sudo-алиасов, автоматических обновлений и очистки экрана.

Отключить startup fetch: создать `~/.config/seqlinux/terminal-no-fetch`.
Shell UI остаётся английским. Старый ble.sh и личный Starship не удаляются.
В узких окнах startup fetch скрывает только ASCII-logo, чтобы строки не переносились;
в широком окне используется исходная конфигурация без изменения её файла.
Если персональный `.bashrc` самостоятельно запускает fetch, перенести этот запуск
в одно место, иначе возможны два приветствия. Известный helper ноутбука подавляется
на время чтения прежнего `.bashrc`, затем выводится один fetch нашего профиля.

## 7. Что ещё не сделано автоматически

- Нет публичного адреса/настоящего release-key: это требует выбора владельца.
- Нет удалённой настройки Proxmox, DNS, NAT или магазина приложений.
- Нет автоматического переключения установленного PC на наши пакеты.
- Нет нового ISO; подготовка следующей сборки уже включает terminal defaults.
- Нет полных системных snapshots/атомарного rollback: откат только трёх пакетов
  не равен безопасному откату всех зависимостей Arch.

Официальные источники:
[makepkg](https://man.archlinux.org/man/makepkg.8.en),
[repo-add](https://man.archlinux.org/man/repo-add.8.en),
[pacman signatures](https://wiki.archlinux.org/title/Pacman/Package_signing),
[Proxmox containers](https://github.com/proxmox/pve-docs/blob/master/pct.adoc),
[Caddy HTTPS](https://caddyserver.com/docs/automatic-https),
[Kitty integration](https://sw.kovidgoyal.net/kitty/shell-integration/),
[fzf](https://github.com/junegunn/fzf).
