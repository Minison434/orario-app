import '../money/money_format.dart';
/// "1 порція", "2 порції", "5 порцій" (Ukrainian plural rules).
String servingsText(int n) {
  final mod10 = n % 10;
  final mod100 = n % 100;
  final word = (mod10 == 1 && mod100 != 11)
      ? 'порція'
      : (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14))
          ? 'порції'
          : 'порцій';
  return '$n $word';
}

/// "45 хв", "1 год", "1 год 20 хв".
String formatMinutes(int minutes) {
  final h = minutes ~/ 60;
  final m = minutes % 60;
  if (h == 0) return '$m хв';
  return m == 0 ? '$h год' : '$h год $m хв';
}

/// Ukrainian UI strings in one place.
/// TODO: migrate to gen-l10n (ARB files) when the number of strings grows.
abstract final class S {
  static const kcal = 'ккал';
  static String kcalApprox(int n) => '≈ ${groupedInt(n)} ккал';
  static const calories = 'Калорії';
  static const kcalTotal = 'всього';
  static const kcalAverage = 'у середньому на день';
  static const kcalGoal = 'Ціль калорій на день';
  static const kcalGoalHint = 'Від 800 до 6\u00A0000 ккал';
  static const kcalGoalInvalid = 'Введіть число від 800 до 6\u00A0000';
  static const kcalDisclaimer =
      'Калорійність орієнтовна і не є медичною порадою. Для дієти чи хвороби порадьтесь з лікарем.';
  static const whereToBuyHint = 'Обраний магазин визначає ціни у всьому застосунку';
  static const goToPlan = 'До плану';
  static const resetFilters = 'Скинути фільтри';
  static const cheapestOption = 'Найвигідніше';
  static const chosenStore = 'Обрано';
  static const openInStore = 'Відкрити в магазині';
  static const copyList = 'Скопіювати список';
  static const listCopied = 'Список скопійовано';
  static const openStoreNote =
      'Додайте ці товари в кошик на сайті чи в застосунку магазину. Ми лише відкриваємо посилання й нічого не передаємо.';
  static const demoPricesOption = 'Орієнтовні демо-ціни';
  static const noLinks = 'Для цього варіанта немає посилань на товари';
  static String storeCoverage(int own, int total) => '$own з $total позицій за цінами магазину';
  static String storeDemoItems(int n) => '$n з демо-цінами';
  static String storeTitle(String name) => 'Товари: $name';
  static const myPlaceTitle = 'Магазини й адреса';
  static const changeAddress = 'Змінити';
  static const useMyLocation = 'Визначити місцезнаходження';
  static const searchAddress = 'Знайти';
  static const searching = 'Шукаю…';
  static const addressNotFound = 'Адресу не знайдено. Уточніть місто, вулицю й номер будинку';
  static const addressTooShort = 'Введіть щонайменше 3 символи';
  static const savedOnDevice = 'Збережено тільки на цьому пристрої';
  static const sourceGps = 'визначено за місцезнаходженням';
  static const sourceAddress = 'вказано адресою';
  static const deleteMyData = 'Видалити мої дані';
  static const dataDeleted = 'Адресу видалено з пристрою';
  static const locationServiceOff =
      'Місцезнаходження вимкнене на телефоні. Увімкніть його в налаштуваннях або введіть адресу вручну.';
  static const locationDenied = 'Доступу до місцезнаходження немає. Введіть адресу вручну.';
  static const locationDeniedForever =
      'Доступ заборонено в налаштуваннях телефону. Дозвольте його там або введіть адресу вручну.';
  static const locationFailed =
      'Не вдалося визначити місцезнаходження. Спробуйте ще раз або введіть адресу.';
  static const nearestStore = 'Найближчий';
  static const noNearbyStore = 'Поблизу (до 50 км) немає магазинів цієї мережі в нашій базі';
  static const account = 'Акаунт';
  static const profile = 'Профіль';
  static const notSetShort = 'не задано';
  static const ownAdd = 'Додати рецепт';
  static const ownNewTitle = 'Новий рецепт';
  static const ownEditTitle = 'Редагувати рецепт';
  static const ownPhotoPick = 'Обрати з галереї';
  static const ownPhotoChange = 'Змінити фото';
  static const ownPhotoRemove = 'Прибрати фото';
  static const ownPhotoBad = 'Не вдалося використати це фото. Потрібен файл JPEG або PNG.';
  static const ownPhotoBig = 'Фото завелике (понад 1,5 МБ). Оберіть інше.';
  static const ownName = 'Назва';
  static const ownServings = 'Порцій';
  static const ownMinutes = 'Хвилин';
  static const ownIngredients = 'Інгредієнти';
  static const ownAddIngredient = 'Додати інгредієнт';
  static const ownAmount = 'К-сть';
  static const ownSteps = 'Кроки';
  static const ownAddStep = 'Додати крок';
  static String ownStepHint(int n) => 'Крок $n';
  static const ownKeeps = 'Зберігається кілька днів';
  static const ownFridge = 'Днів у холодильнику';
  static const ownFreezer = 'Можна заморожувати (до 3 міс.)';
  static const ownVideo = 'Посилання на відео (необов\'язково)';
  static const ownVideoHint = 'https://...';
  static const ownVideoOpen = 'Відео';
  static const ownSave = 'Зберегти рецепт';
  static const ownLimit = 'Можна мати до 100 власних рецептів. Видаліть непотрібні.';
  static const ownDelete = 'Видалити рецепт';
  static const ownDeleteAsk = 'Видалити цей рецепт? Це не можна скасувати.';
  static const ownEdit = 'Редагувати';
  static const ownPickTitle = 'Оберіть продукт';
  static const ownSearchProduct = 'Пошук продукту';
  static String ownCustom(String name) => 'Додати свій продукт «$name»';
  static const ownCustomNote = 'Свій продукт без ціни й калорій';
  static const familyTitle = "Сім'я";
  static const familyEmpty = "Поки нікого. Додайте членів сім'ї, щоб порції й калорії рахувалися на всіх.";
  static const familyAdd = 'Додати';
  static const familyEdit = "Член сім'ї";
  static const familyType = 'Хто це';
  static const familyName = "Ім'я (необов'язково)";
  static const familyPercent = 'Порція від стандартної';
  static const familyKcal = 'Калорії на день';
  static const familyDelete = 'Видалити';
  static const typeAdult = 'Дорослий';
  static const typeTeen = 'Підліток';
  static const typeChild = 'Дитина';
  static const typeToddler = 'Малюк';
  static const typeSenior = 'Літня людина';
  // Family group (sharing the plan, budget and shopping with other people).
  static const groupTitle = 'Сімейна група';
  static const groupSubtitle = 'Спільний план, бюджет і покупки з близькими.';
  static const groupNeedAccount = 'Щоб створити групу або приєднатися, потрібен акаунт.';
  static const groupNone = 'Ви ще не в групі. Створіть свою або приєднайтеся за кодом запрошення.';
  static const groupCreate = 'Створити групу';
  static const sharedPlan = 'Спільний план · група';
  static const viewOnlyPlan = 'Ви лише переглядаєте цей план';
  static const viewOnlyBudget = 'Бюджет групи може змінювати тільки власник або учасник';
  static const viewOnlyList = 'Ви лише переглядаєте список';
  static const groupCopyPlanTitle = 'Перенести мій план у спільний?';
  static const groupCopyPlanBody =
      'Страви з вашого плану побачать усі учасники групи. Ваш особистий план залишиться на телефоні. Власні рецепти не переносяться: їх бачите тільки ви.';
  static const groupCopyPlanYes = 'Перенести';
  static const groupCopyPlanNo = 'Почати з порожнього';
  static const ownRecipeNotShared = 'Власні рецепти недоступні у спільному плані: їх бачите тільки ви';
  static const groupJoinTitle = 'Є код запрошення?';
  static const groupCodeLabel = 'Код запрошення';
  static const groupJoin = 'Приєднатися';
  static const groupMembers = 'Учасники';
  static const groupYou = 'Ви';
  static String groupMemberN(int n) => 'Учасник $n';
  static const groupMyName = 'Моє ім\'я в групі';
  static const groupMyNameSet = 'Вказати ім\'я';
  static const groupMyNameHelp =
      'Необов\'язково. Ім\'я побачать лише учасники цієї групи. Можна залишити порожнім.';
  static const groupMyNameSave = 'Зберегти';
  static const roleOwner = 'Власник';
  static const roleMember = 'Учасник';
  static const roleGuest = 'Гість';
  static const roleChild = 'Дитина';
  static const roleOwnerHint = 'Керує групою і запрошує';
  static const roleMemberHint = 'Змінює план і бюджет';
  static const roleGuestHint = 'Тільки дивиться';
  static const roleChildHint = 'Дивиться план і позначає «куплено»';
  static const groupInviteTitle = 'Запросити';
  static const groupInviteButton = 'Створити запрошення';
  static const groupInviteCode = 'Код запрошення (дійсний 7 днів)';
  static const groupInviteShare = 'Передайте код тому, кого запрошуєте. Хто знає код, той може приєднатися.';
  static const groupPending = 'Очікують відповіді';
  static const groupRevoke = 'Скасувати';
  static const groupCopy = 'Скопіювати';
  static const groupCopied = 'Код скопійовано';
  static const groupChangeRole = 'Змінити роль';
  static const groupRemove = 'Видалити з групи';
  static const groupLeave = 'Вийти з групи';
  static const groupDelete = 'Видалити групу';
  static const groupLeaveAsk = 'Вийти з групи? Спільні дані лишаться в групі.';
  static const groupDeleteAsk = 'Видалити групу для всіх учасників?';
  static const groupRemoveAsk = 'Видалити цього учасника з групи?';
  static const groupConfirm = 'Так';
  static const groupCancel = 'Скасувати';
  static const groupErrorRule = 'Ця дія не дозволена.';
  static const groupErrorCode = 'Код не підійшов: його немає, він уже використаний або прострочений.';
  static const groupErrorUnavailable = 'Групи зараз недоступні. Спробуйте пізніше.';
  static const adjustPortions ="Підлаштувати порції під сім'ю";
  static String portionsFraction(double n) => n == n.roundToDouble()
      ? servingsText(n.round())
      : '${n.toStringAsFixed(1).replaceAll('.', ',')} порції';
  static const accountGuest = 'Гість';
  static const signInOrUp = 'Увійти або зареєструватися';
  static const signInTitle = 'Вхід';
  static const signUpTitle = 'Реєстрація';
  static const emailLabel = 'Електронна пошта';
  static const passwordLabel = 'Пароль';
  static const passwordAgain = 'Повторіть пароль';
  static const signInButton = 'Увійти';
  static const signUpButton = 'Створити акаунт';
  static const forgotPassword = 'Забули пароль?';
  static const continueGoogle = 'Продовжити з Google';
  static const continueGuest = 'Продовжити як гість';
  static const orWord = 'або';
  static const haveAccount = 'Вже є акаунт? Увійти';
  static const noAccount = 'Немає акаунта? Зареєструватися';
  static const resetTitle = 'Відновлення пароля';
  static const resetSend = 'Надіслати лист';
  static const resetSent =
      'Якщо акаунт із такою поштою існує, ми надіслали лист для відновлення пароля.';
  static const passwordRules = 'Щонайменше 8 символів, з літерою та цифрою';
  static const enterPassword = 'Введіть пароль';
  static const signOut = 'Вийти';
  static const deleteAccount = 'Видалити акаунт';
  static const deleteConfirmTitle = 'Видалити акаунт?';
  static const deleteConfirmBody =
      'Акаунт буде видалено назавжди. Дані на цьому пристрої залишаться.';
  static const deleteGroupOwnerNote =
      'Ви власник групи: група й спільні план, бюджет і покупки буде видалено для всіх її учасників.';
  static const deleteGroupMemberNote =
      'Ви вийдете з сімейної групи; вона залишиться в інших учасників.';
  static const verifyEmail = 'Підтвердіть пошту: ми надіслали вам лист.';
  static const resendVerify = 'Надіслати лист ще раз';
  static const verificationSent = 'Лист надіслано';
  static const signedInWithGoogle = 'Вхід через Google';
  static const authInvalidEmail = 'Некоректна адреса пошти';
  static const authWeakPassword = 'Пароль має бути не коротший за 8 символів, з літерою та цифрою';
  static const authPasswordsDiffer = 'Паролі не збігаються';
  static const authEmailInUse = 'Акаунт із такою поштою вже існує';
  static const authWrongCredentials = 'Неправильна пошта або пароль';
  static const authUserDisabled = 'Акаунт заблоковано';
  static const authTooMany = 'Забагато спроб. Спробуйте пізніше';
  static const authNetwork = "Немає з'єднання з інтернетом";
  static const authUnavailable = 'Вхід у цій збірці недоступний';
  static const authRecentLogin = 'Для видалення потрібно увійти ще раз';
  static const authUnknown = 'Щось пішло не так. Спробуйте ще раз';
  static const consentUpdated = 'Ми оновили умови';
  static String consentAgeNote(int age) =>
      'Натискаючи кнопку, ви підтверджуєте, що вам від $age років, і приймаєте Умови користування та Політику конфіденційності.';
  static const consentAccept = 'Прийняти й продовжити';
  static const aboutApp = 'Про застосунок';
  static String aboutVersion(String v) => 'Версія $v';
  static const aboutSources = 'Джерела даних';
  static const aboutSourcesBody =
      "Ціни та адреси магазинів взято з публічних сторінок мереж, координати: © учасники OpenStreetMap (ліцензія ODbL, openstreetmap.org/copyright). Назви магазинів належать їхнім власникам; застосунок з ними не пов'язаний. Калорії орієнтовні, за даними USDA FoodData Central і довідковими значеннями, не є медичною порадою.";
  static const navToday = 'Сьогодні';
  static String dishesCount(int n) => n == 0
      ? 'Поки нічого не заплановано'
      : n == 1
          ? '1 страва'
          : (n % 10 >= 2 && n % 10 <= 4 && (n % 100 < 12 || n % 100 > 14))
              ? '$n страви'
              : '$n страв';
  static String leftoverTeaser(int n) => 'Із залишків можна приготувати: $n';
  static const planner = 'План';
  static const recipes = 'Рецепти';
  static const shopping = 'Покупки';
  static const budget = 'Бюджет';
  static const settings = 'Налаштування';

  static const search = 'Пошук рецептів';
  static const perServing = 'за порцію';
  static const ingredients = 'Інгредієнти';
  static String showMore(int n) => 'Показати ще $n';
  static const showFewer = 'Згорнути';
  static const steps = 'Приготування';
  static const vesselPot = 'Каструля';
  static const vesselPan = 'Сковорода';
  static const vesselDish = 'Форма для запікання';
  static const vesselBowl = 'Миска';
  static const vesselTray = 'Деко';
  static String vesselLine(String kind, String size, int count) =>
      count > 1 ? '$kind $size × $count' : '$kind $size';
  static const vesselLabel = 'Посуд';
  static const prepTitle = 'Заготовка';
  static String prepFridge(String days) => 'у холодильнику до $days';
  static String prepFreezer(String months) => 'у морозилці до $months';
  static const prepNote = 'Остудіть за годину й одразу приберіть у холодильник. Розігрівайте до гарячого в середині.';
  static const incompletePrice = 'ціна неповна';
  static const nothingFound = 'Нічого не знайдено';

  static const yourRating = 'Ваша оцінка';
  static const sortDefault = 'Типово';
  static const sortRating = 'За оцінкою';
  static const sortMenu = 'Сортування';
  static const sortTimeShort = 'За часом';
  static const sortName = 'За назвою';
  static const sortTime = 'За часом приготування';
  static String rateTooltip(int n) => 'Оцінка $n з 5';

  static const planTitle = 'План';
  static const periodDay = 'День';
  static const periodWeek = 'Тиждень';
  static const periodMonth = 'Місяць';
  static const removeDish = 'Прибрати страву';
  static const emptyDay = 'Нічого не заплановано';
  static const chooseDish = 'Оберіть страву';
  static String pickerForMeal(String meal) => 'Для: ${meal.toLowerCase()}';
  static const pickerAll = 'Усі страви';
  static const pickerRecent = 'Нещодавні';
  static const pickerFavorites = 'Улюблені';
  static const pickerNoRecent = 'Ви ще не планували страв. Тут будуть ті, що були в плані.';
  static const pickerNoFavorites = 'Поки немає улюблених. Оцініть страву на 4 або 5 зірок.';
  static const batchTitle = 'Приготувати раз';
  static String batchLead(String days) =>
      "Приготуйте одну велику партію й з'їжте за кілька днів. Страва зберігається в холодильнику до $days.";
  static const batchPortions = 'Порцій усього';
  static const batchDays = 'На скільки днів';
  static const batchAdd = 'Додати в план';
  static const batchMake = 'Приготувати на кілька днів';
  static String batchCookLine(String portions, String days) => 'Готуємо: $portions на $days';
  static String batchFromLine(String date, String left) => 'Із заготовки від $date, $left';
  static const batchLastDay = 'останній день зберігання';
  static String batchLeft(String days) => 'ще $days';
  static const batchExpired = 'Термін зберігання минув';
  static const copyDay = 'Копіювати день';
  static const copyDayTitle = 'Копіювати страви цього дня';
  static const copyDayHint = 'Страви додадуться до вже запланованих, повторів не буде.';
  static const copyOtherDaysOfWeek = 'На інші дні тижня';
  static const copySameWeekday = 'Щотижня в цей самий день';
  static const copyOtherDaysOfMonth = 'На всі інші дні місяця';
  static const copyPickDates = 'Обрати дати…';
  static String copyDaysCount(int n) => n == 1 ? '1 день' : (n % 10 >= 2 && n % 10 <= 4 && (n % 100 < 12 || n % 100 > 14)) ? '$n дні' : '$n днів';
  static String copiedTo(int dishes, int days) => 'Скопійовано: ${dishesCount(dishes)} на ${copyDaysCount(days)}';
  static const copyNothingNew = 'Нічого додавати: ці страви вже є в обраних днях';
  static const copyButton = 'Копіювати';
  static String selectedDays(int n) => 'Обрано: $n';
  static const purchaseCost = 'Купити (цілі упаковки)';
  static const moreInfo = 'Докладніше';
  static const leftoverCost = 'Залишків';
  static const missingPrices = 'Частини цін немає, суми неповні';
  static const prevPeriod = 'Назад';
  static const nextPeriod = 'Далі';
  static const breakfast = 'Сніданок';
  static const lunch = 'Обід';
  static const dinner = 'Вечеря';
  static const snack = 'Перекус';

  static String useByDate(String date) => 'Використати до $date (орієнтовно)';
  static String useBySoon(String date) => 'Скоро зіпсується: використати до $date';
  static const fromLeftovers = 'Що ще приготувати із залишків';
  static const fromLeftoversHint = 'Продукти, що залишаться після покупок';
  static String coversPortions(int n) => 'Вистачає на ${servingsText(n).replaceFirst('порція', 'порцію')}';
  static const missingLabel = 'Не вистачає';
  static const extraBuy = 'докупити';
  static const addToPlan = 'Додати в план';
  static const addedToPlan = 'Додано в план';
  static const pickMeal = 'Оберіть прийом їжі';
  static const needed = 'Потрібно';
  static const buy = 'Купити';
  static const leftover = 'залишиться';
  static const noPriceShort = 'ціни немає';
  static const monthListNote =
      'Упаковки рахуються одразу на весь місяць. Продукти, що швидко псуються, краще купувати частинами.';
  static String boughtOf(int done, int total) => 'Куплено:\u00a0$done\u00a0з\u00a0$total';
  static String packsText(int packs, String size) => '$packs × $size';

  static const budgetNotSet = 'Бюджет не задано';
  static const setBudget = 'Задати бюджет';
  static const changeBudget = 'Змінити';
  static const removeBudget = 'Прибрати';
  static const budgetLimit = 'Бюджет';
  static const budgetLeft = 'Залишилось';
  static const budgetHint = 'Сума в гривнях, наприклад 1500 або 1500,50';
  static const budgetInvalid = 'Введіть суму більше нуля';
  static const cancel = 'Скасувати';
  static const save = 'Зберегти';
  static const budgetAutoNote = 'Вкажіть суму на тиждень, і ми покажемо, чи вкладається меню';
  static const budgetPeriodLabel = 'На який період ця сума';
  static const perDayLabel = 'на день';
  static const perWeekLabel = 'на тиждень';
  static const perMonthLabel = 'на місяць';

  static const aisleProduce = 'Овочі та фрукти';
  static const aisleDairy = 'Молочні продукти та яйця';
  static const aisleMeat = "М'ясо та риба";
  static const aisleGrocery = 'Бакалія';
  static const aisleBakery = 'Хліб';
  static const aisleFrozen = 'Заморожене';
  static const aisleOther = 'Інше';

  static const theme = 'Тема';
  static const themeSystem = 'Як у системі';
  static const themeLight = 'Світла';
  static const themeDark = 'Темна';

  // Portion profile.
  static const familySelf = "Це я";
  static const portionTitle = 'Моя порція';
  static const portionReset = 'Скинути до стандартної';
  static String portionAmount(int amount, bool ml, int percent) =>
      '$amount ${ml ? 'мл' : 'г'} · $percent%';
  static const portionPotatoCutlet = 'Картопля з котлетами';
  static const portionSoup = 'Суп';
  static const portionPasta = 'Макарони';
  static const portionPorridge = 'Каша';
  static const portionSalad = 'Салат';
  static String portionSliderLabel(String dish, int percent) => '$dish, $percent%';

  // Food preferences (goal, meals, allergens, equipment).
  static const foodPrefsTitle = 'Харчування';
  static const foodPrefsReset = 'Скинути';
  static const foodGoalTitle = 'Ваша мета';
  static const foodGoalHealthy = 'Харчуватися здорово';
  static const foodGoalHealthyHint = 'Без змін у калоріях';
  static const foodGoalMaintain = 'Підтримувати вагу';
  static const foodGoalMaintainHint = 'Збалансовано, без обмежень';
  static const foodGoalLose = 'Схуднути';
  static const foodGoalLoseHint = 'Калорій на 15% менше за вашу ціль';
  static const foodGoalGain = 'Набрати масу';
  static const foodGoalGainHint = 'Калорій на 15% більше за вашу ціль';
  static const foodMealsTitle = 'Прийоми їжі';
  static const foodMealsTwo = '2 · обід, вечеря';
  static const foodMealsThree = '3 · зі сніданком';
  static const foodSnacks = 'Додати перекус';
  static const foodAllergensHint =
      'Страви з цими продуктами сховаємо зі списків і планів. Позначка «ймовірно містить» '
      'визначається за складом продуктів, тож завжди перевіряйте склад на упаковці.';
  static const foodEquipmentHint =
      'Плита є завжди. Зніміть позначку з того, чого немає, і рецепти для цієї техніки сховаються.';
  static const foodStove = 'Плита';
  static const allergenLactose = 'Лактоза (молочне)';
  static const allergenGluten = 'Глютен';
  static const allergenNuts = 'Горіхи';
  static const allergenSeafood = 'Риба й морепродукти';
  static const allergenPork = 'Свинина';
  static const allergenEggs = 'Яйця';
  static const allergenSoy = 'Соя';
  static const allergenMushrooms = 'Гриби';
  static const equipmentOven = 'Духовка';
  static const equipmentMicrowave = 'Мікрохвильовка';
  static const equipmentAirfryer = 'Аерофритюрниця';
  static const equipmentMulticooker = 'Мультиварка';
  static const equipmentBlender = 'Блендер';
  static const equipmentGrill = 'Гриль';

  // Dishes hidden or flagged by the food settings.
  static String hiddenByPrefs(int n) => 'Сховано за вашими налаштуваннями: $n';
  static const showAllDishes = 'Показати всі';
  static const hideDishesAgain = 'Сховати';
  static String mayContain(String names) => 'Ймовірно містить: $names';
  static String needsEquipment(String names) => 'Потрібно: $names';

  // "Скласти тиждень" (auto plan).
  static const autoPlanTitle = 'Скласти тиждень';
  static const autoPlanNoBudget = 'Задайте бюджет, і ми підберемо страви під нього.';
  static String autoPlanPartial(int filled, int total) =>
      'Знайшли страви лише для $filled з $total місць.';
  static const autoPlanAnother = 'Інший варіант';
  static const autoPlanAccept = 'Додати в план';
  static const autoPlanDone = 'Тиждень складено';
  static const autoPlanWeekPassed = 'Цей тиждень уже минув. Перейдіть на наступний.';
  static const autoPlanNoDishes =
      'Немає страв, що підходять до ваших налаштувань. Змініть алергени або техніку в профілі.';
  static const autoPlanNothingToAdd = 'Усі місця тижня вже заповнені.';
  static String autoPlanFillsEmpty(int n) => 'Уже в плані цього тижня: $n. Їх не чіпаємо.';

  // Sharing the shopping list.
  static const shoppingShare = 'Поділитися списком';
  static String shoppingShareTitle(String period) => 'Список покупок · $period';
  static String shoppingShareTotal(String uah) => 'Разом: $uah';
  static const shoppingShareCopied = 'Список скопійовано, вставте його в чат';
  static const shoppingShareNothing = 'Усе вже куплено';

  // Cooking mode.
  static const cookStart = 'Готувати';
  static const cookNext = 'Далі';
  static const cookPrev = 'Назад';
  static const cookFinish = 'Готово';
  static const cookIngredients = 'Інгредієнти';
  static String cookTimer(String label) => 'Таймер $label';
  static String cookTimerDone(String label) => 'Таймер $label: час вийшов';

  // Hand-added shopping items.
  static const extrasTitle = 'Додатково';
  static const extrasDelete = 'Видалити';
  static const extrasClearBought = 'Прибрати куплене';

  // Cooking time of a day.

  // First-run questions.
  static const welcomeSkip = 'Пропустити';
  static const welcomePeopleTitle = 'Скільки вас за столом?';
  static const welcomeChildren = 'Є дитина до 12 років';
  static const welcomeMealsTitle = 'Скільки разів на день ви їсте?';
  static const welcomeAllergensTitle = 'Що вам не можна?';
  static const welcomeBudgetTitle = 'Скільки готові витрачати на тиждень?';
  static const welcomeBudgetHint = 'Наприклад, 1500';
  static const welcomeBudgetInvalid = 'Введіть суму цифрами, від 1 до 1 000 000';
  static const welcomeMakePlan = 'Скласти мій тиждень';

  // Import of a recipe from pasted text.
  static const pasteButton = 'Вставити текст рецепта';
  static const pasteRead = 'Розібрати';
  static const pasteHint =
      'Скопіюйте рецепт з сайту, чату чи підпису під відео й вставте його сюди. Ми самі знайдемо назву, інгредієнти й кроки. Нічого нікуди не надсилається.';
  static const pastePlaceholder = 'Борщ\nІнгредієнти:\n300 г буряка\n2 ст. л. олії\nПриготування:\n1. Нарізати буряк...';
  static const pasteNothing = 'У тексті не знайшлося рецепта. Додайте рядки на кшталт «200 г борошна».';
  static String pasteDone(int lines, int steps, int skipped) =>
      'Додано інгредієнтів: $lines, кроків: $steps${skipped > 0 ? '. Не розібрано рядків: $skipped, додайте їх вручну.' : '.'}';

  // Saved recipes ("Хочу приготувати").
  static const savedAdd = 'Зберегти: хочу приготувати';
  static const savedRemove = 'Прибрати із збережених';

  static const recipeShare = 'Поділитися рецептом';
  static const recipeShareCopied = 'Рецепт скопійовано, вставте його в чат';
}
