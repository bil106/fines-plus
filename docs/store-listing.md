# Google Play: карточки и Data Safety

## Fines+ (uk)

**Название** (≤30): `Fines+: Штрафи та витрати авто`

**Краткое описание** (≤80): `Штрафи, витрати на авто, пальне, страховка та нагадування про ТО.`

Подписи к скриншотам:

1. Усе про ваше авто в одному місці
2. Не пропускайте важливі нагадування
3. Контролюйте витрати на пальне
4. Зберігайте історію обслуговування
5. Дізнайтеся, скільки коштує ваше авто

Автоматическую проверку штрафов рекламировать только после подтверждения, что она работает.

## CarPapers (en)

**Название**: `CarPapers: Car Expense Tracker`

**Краткое описание**: `Track fuel, expenses, maintenance and insurance reminders in one place.`

Подписи к скриншотам:

1. See What Your Car Really Costs
2. Track Every Fuel Expense
3. Never Miss a Service
4. Keep Your Insurance Up to Date
5. All Your Cars in One Place

## CarPapers (es)

**Название**: `CarPapers: Gastos del coche`

**Краткое описание**: `Controla combustible, gastos, mantenimiento y seguro de tu coche.`

Скриншоты снимать с заполненными графиками, суммами, автомобилями и историей обслуживания.

## Data Safety (оба приложения)

Составлено по зависимостям и коду. Перед отправкой сверить с опубликованной сборкой и
документацией Data Safety каждого SDK.

| Категория Play | Что именно | Источник |
|---|---|---|
| Email, имя, ID пользователя | вход по email, Google, Facebook, Apple | Firebase Auth, Firestore |
| Фото | фото автомобиля | Firebase Storage |
| Другой пользовательский контент | авто, госномер, расходы, страховка, напоминания | Firestore |
| История покупок | статус подписки | Google Play Billing, Firestore |
| Местоположение (приблизительное) | карты и поиск АЗС, СТО, моек | Google Maps / Places |
| Действия в приложении | события | Firebase Analytics |
| Журналы сбоев, диагностика | отчёты о сбоях | Firebase Crashlytics |
| ID устройства и рекламный ID | реклама, аналитика, push-токен | AdMob, Analytics, FCM |

Также в декларации: данные передаются по HTTPS; удаление аккаунта доступно в настройках приложения.
