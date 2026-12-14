# Pritunl HA lab

Окремий root з локальним state для профілю `awslab`, account `768814603451`, регіону `eu-central-1`. Розгорнуто два хости Pritunl у різних зонах доступності й одну спільну MongoDB на EC2. Обидва хости підключені до бази. До VPN-сервера поки прив’язаний лише Host 1. Перемикання VPN ще не перевірено.

## Межі відповідальності

| Файл | Призначення |
| --- | --- |
| [network.tf](network.tf) | Читає Common VPC, публічну підмережу й таблицю маршрутів за тегами та мережевими атрибутами. Цими об’єктами керує [network](../network/). |
| [subnets.tf](subnets.tf) | Приватна підмережа MongoDB та публічна підмережа Host 2 |
| [routing.tf](routing.tf), [elastic-ip.tf](elastic-ip.tf) | NAT Gateway для виходу БД, таблиця маршрутів, асоціації та EIP |
| [security-groups.tf](security-groups.tf) | Окремі SG для VPN і БД. TCP 27017 дозволено лише від HA VPN SG. |
| [iam.tf](iam.tf) | Окремі ролі SSM та доступ до параметра підключення |
| [compute.tf](compute.tf), [templates](templates/) | EC2 та скрипти першого запуску |
| [providers.tf](providers.tf), [variables.tf](variables.tf), [outputs.tf](outputs.tf) | Backend, обмеження AWS, параметри та ID інстансів |

Не використовуйте state старого Pritunl у цьому каталозі. Для наявного стенда потрібен його власний `terraform.tfstate`. Якщо після clone Terraform пропонує створити весь стенд, відновіть HA state до продовження. Зміна імен файлів не потребує імпорту або переміщення ресурсів.

## Конфігурація VPN у спільному HA state

[Організація](organizations.tf), [тестовий користувач](users.tf) і [сервер](servers.tf) належать тому ж state, що й ресурси HA. Старий каталог `../pritunl` керує іншою інсталяцією. Для повного plan/apply спершу відкрийте наведений нижче SSM-тунель до Host 1 на порту 18443. Для поточного стенда залиште `enable_host2 = true` у локальному `terraform.tfvars`. Для нових інсталяцій за замовчуванням Host 2 вимкнений. Файл також містить `pritunl_api_token`, `pritunl_api_secret` та `pritunl_host1_id` (UUID Pritunl). Токен і секрет передаються як ephemeral variables. Не публікуйте tfvars, state або плани.

Сервер `aws-lab-ha-vpn` використовує пул `10.250.100.0/24` та UDP 19649. Для Common і Dev увімкнено SNAT, тому цілі бачать приватну адресу HA-хоста. Старий маршрут до пулу залишається за старою інсталяцією. Не вмикайте Cloud Route Advertisement на HA для цього ж пулу. Для режиму без NAT потрібен інший пул або узгоджене перенесення маршруту. Для тесту завантажте новий профіль `ha-test` із Web UI цього стенда. Адресу активного хоста перевірте у вкладці **Hosts**. Порт OpenVPN — UDP `19649`.

## Перевірка з кореня репозиторію

```bash
test "$(aws --profile awslab --region eu-central-1 sts get-caller-identity --query Account --output text)" = 768814603451 || exit 1
terraform -chdir=terraform/pritunl-ha init -lockfile=readonly
terraform -chdir=terraform/pritunl-ha fmt -check
terraform -chdir=terraform/pritunl-ha validate
# Після відкриття тунелю в іншому терміналі
terraform -chdir=terraform/pritunl-ha plan
```

Web UI доступний через [localhost:18443](https://localhost:18443) протягом SSM-сесії. Єдине вхідне правило HA VPN SG дозволяє UDP `19649` з `0.0.0.0/0`. Публічний доступ до TCP `443` і `22` закритий. Номер порту для сервера та SG задається в `local.vpn_port` у [servers.tf](servers.tf).

```bash
host_id=$(terraform -chdir=terraform/pritunl-ha output -json nodes | jq -er .host1) || exit 1
aws --profile awslab --region eu-central-1 ssm start-session \
  --target "$host_id" --document-name AWS-StartPortForwardingSession \
  --parameters '{"portNumber":["443"],"localPortNumber":["18443"]}'
```

## Host 2 та перевірка Multi-Host Failover

Перевірте статус і кількість хостів у Enterprise. [Pritunl автоматично коригує оплату за кількість хостів](https://docs.pritunl.com/kb/vpn/getting-started/subscription). Окремий ключ для приєднання до спільної БД не вводьте.

З відкритим SSM-тунелем до Host 1 перегляньте план з кореня репозиторію.

```bash
umask 077
terraform -chdir=terraform/pritunl-ha plan -input=false -var=enable_host2=true -out=host2.tfplan
```

Перше розгортання Host 2 додає сім ресурсів — підмережу `10.10.32.0/24` в `eu-central-1b`, асоціацію з наявною публічною таблицею, EC2, EIP, IAM role, policy та instance profile. Перевірте, що немає змін чинних ресурсів. Після погодження збережіть `enable_host2 = true` в локальному `terraform.tfvars` для наступних планів. Залиште `bootstrap_http = false`. Host 2 використовує офіційні HTTPS-репозиторії й версії Pritunl та OpenVPN з Host 1 на момент підготовки. Перед повторним створенням звірте версії через `rpm -q pritunl pritunl-openvpn` на Host 1.

Після розгортання перевірте вузол через Session Manager.

```bash
host2_id=$(terraform -chdir=terraform/pritunl-ha output -json nodes | jq -er .host2) || exit 1
aws --profile awslab --region eu-central-1 ssm start-session --target "$host2_id"
```

У сесії Host 2 виконайте команди без виведення URI та облікових даних.

```bash
sudo cloud-init status --long
systemctl is-active pritunl
rpm -q pritunl pritunl-openvpn
sudo ss -tnp state established dst 10.10.31.10:27017
```

У **Hosts** мають бути два різні ID зі статусом online. Звірте їхні публічні адреси з EIP і перевірте статус підписки для двох хостів. Єдина MongoDB в `eu-central-1a` залишається точкою відмови.

Приєднання до БД не додає Host 2 до `host_ids` сервера в [servers.tf](servers.tf). На наступному етапі окремо погодьте прив’язку обох хостів до наявного сервера. За [Multi-Host Failover](https://docs.pritunl.com/kb/vpn/tutorials/multi-host-servers) з `Replication Count = 1` VPN одночасно працює лише на одному хості. Перевірте обидві адреси UDP `19649` в оновленому профілі без публікації ключів. Перемикання потребує окремого клієнтського тесту.

## MongoDB та можливий перехід на Atlas

Сьогодні MongoDB працює на `10.10.31.10` в eu-central-1a. NAT Gateway забезпечує вихід із приватної підмережі для пакетів і SSM. Host 1 в `eu-central-1a` та Host 2 в `eu-central-1b` підключаються до `10.10.31.10:27017/pritunl` через TLS з автентифікацією та перевіркою CA. Локальний mongod на VPN-хостах не потрібен. Відмова БД або її AZ впливає на весь стенд.

Скрипт першої ініціалізації БД генерує пароль і CA та записує дані підключення в SSM SecureString `/pritunl-ha/v1/connection` поза Terraform. Не запускайте його повторно поверх існуючої бази. Параметр зберігається незалежно від state. Пароль адміністратора БД та ключ CA зберігаються на DB EC2. Потрібні окремі захищені резервні копії й оновлення серверного сертифіката до завершення його 365-денного строку.

Варіант для керованого replica set — [MongoDB Atlas Dedicated](https://docs.pritunl.com/docs/mongodb-atlas) у тому самому регіоні. Для [PrivateLink](https://www.mongodb.com/docs/atlas/security-private-endpoint/) потрібен M10 або вище та окрема endpoint SG. Порти Atlas можуть змінюватися в діапазоні TCP 1024–65535. Обмежте правила парою SG між хостами й endpoint. Якщо обов’язковий лише TCP 27017, спочатку узгодьте іншу схему приватного підключення.

1. Вибрати Atlas Project, розмір кластера, резервування й бюджет. Перевірити DNS, TLS і підтримку URI поточною версією Pritunl.
2. Зберегти backup БД та Host ID. Перевірити відновлення на окремій базі. Для фінального перенесення зупинити записи лише на HA-стенді.
3. Окремо змінити bootstrap майбутніх хостів і конфігурацію вже запущеного Host 1 через SSM. Новий секрет тримати поза state. Зміна user-data сама по собі не переналаштує чинний хост.
4. Перевірити вхід, Host ID, профілі й підключення. Зберегти можливість повернення на стару БД до приймання результату.
5. Лише після приймання прибрати залежності від DB EC2, її IAM, SG і NAT Gateway, якщо вони більше не потрібні. Перед видаленням перевірити окремий план. Міграція ще не виконана.
