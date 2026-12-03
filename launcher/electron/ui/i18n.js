'use strict';
window.i18n = (() => {
  const ru = {
    'Install Demiurges': 'Установить Demiurges', 'Installing… {percent}%': 'Установка… {percent}%',
    'WELCOME TO DEMIURGES': 'ДОБРО ПОЖАЛОВАТЬ В DEMIURGES', 'Your adventure starts here': 'Начало вашего приключения',
    'Install the latest game here. The launcher will download it, check your graphics and get everything ready to play.': 'Установите последнюю версию игры. Лаунчер скачает её, проверит видеокарту и подготовит всё к запуску.',
    'You’ll need your original Etherlords game files. Choose their folder when the game first opens.': 'Вам понадобятся файлы оригинальной игры «Демиурги». Выберите их папку при первом запуске игры.',
    'Launcher {launcher}  ·  Game not installed': 'Лаунчер {launcher}  ·  Игра не установлена', 'Not installed': 'Не установлена',
    'Graphics will be checked after installation.': 'Графика будет проверена после установки.',
    'Ready to install Demiurges.': 'Всё готово к установке Demiurges.', 'Preparing your installation…': 'Подготовка установки…',
    'Demiurges {game} is ready to install': 'Demiurges {game} готова к установке',
    'Choose Install Demiurges above to download the game. Graphics will be checked automatically afterwards.': 'Нажмите «Установить Demiurges» выше. После загрузки игры лаунчер автоматически проверит графику.',
    'Demiurges installed': 'Demiurges установлена', 'Demiurges installed. Checking your graphics…': 'Demiurges установлена. Проверяем графику…',
    'Install Demiurges before changing graphics settings or playing.': 'Установите Demiurges перед настройкой графики или запуском игры.',
    'LAUNCHER': 'ЛАУНЧЕР', 'THE WORLDS AWAIT': 'МИРЫ ЖДУТ ВАС',
    'Language': 'Язык', 'Minimize': 'Свернуть', 'Maximize or restore': 'Развернуть или восстановить', 'Close': 'Закрыть',
    'Play': 'Играть', 'Graphics': 'Графика', 'Updates': 'Обновления', 'Launcher options': 'Настройки запуска',
    'Graphics card': 'Видеокарта', 'Automatic · {name}': 'Автоматически · {name}', 'Integrated GPU': 'Встроенная видеокарта',
    'Switching graphics card…': 'Переключаем видеокарту…',
    'That graphics adapter is no longer available.': 'Эта видеокарта больше недоступна.',
    'Renderer': 'Рендерер', 'Compatibility · OpenGL': 'Совместимость · OpenGL', 'Forward+ · Vulkan': 'Forward+ · Vulkan',
    'Upscaling': 'Масштабирование', 'Off · native resolution': 'Выкл. · родное разрешение', 'Quality': 'Качество',
    'Native AA': 'Сглаживание', 'Balanced': 'Баланс', 'Performance': 'Скорость',
    'AMD FSR · works at native resolution': 'AMD FSR · работает в родном разрешении',
    'Path-traced lighting': 'Трассировка путей', 'Natural light and reflections': 'Естественный свет и отражения',
    'Frame generation': 'Генерация кадров', 'Smoother motion with supported hardware': 'Плавное движение на совместимых видеокартах',
    'Ray reconstruction': 'Реконструкция лучей', 'Requires DLSS and path-traced lighting': 'Нужны DLSS и трассировка путей',
    'Requires Forward+ · Vulkan': 'Требуется Forward+ · Vulkan', 'Choose an upscaler to enable': 'Сначала выберите масштабирование',
    'Test graphics': 'Проверить графику', 'Save settings': 'Сохранить', 'GRAPHICS CHECK': 'ПРОВЕРКА ГРАФИКИ',
    'Keep your worlds up to date.': 'Всё готово к новым приключениям.', 'INSTALLED': 'УСТАНОВЛЕНО', 'Game': 'Игра', 'Launcher': 'Лаунчер',
    'Ready when you are': 'Проверим обновления?', 'Check for the latest game and launcher releases. Your saves and preferences stay with you.': 'Проверьте новые версии игры и программы запуска. Сохранения и настройки останутся с вами.',
    'Check for updates': 'Проверить обновления', 'Download and install': 'Скачать и установить', 'Restart launcher': 'Перезапустить',
    'Previous game version': 'Предыдущая версия игры', 'If an update causes trouble, restore the previous installed version.': 'Если после обновления возникли проблемы, вернитесь к предыдущей установленной версии.',
    'Restore previous version': 'Восстановить предыдущую версию', 'Loading your settings…': 'Загрузка настроек…', 'Reading installation…': 'Чтение версий…',
    'Cancel': 'Отмена', 'Play in Compatibility mode': 'Запуск в режиме совместимости', 'Logs': 'Журнал', 'Open diagnostic logs': 'Открыть журналы диагностики',
    'Unsaved changes': 'Есть изменения', 'Game is running': 'Игра запущена', 'Ready to play.': 'Можно играть.',
    'Game {game}  ·  Launcher {launcher}': 'Игра {game}  ·  Лаунчер {launcher}', 'Graphics adapter': 'Видеокарта',
    'Restart': 'Перезапуск', 'Unable to check for updates': 'Не удалось проверить обновления',
    'Checking graphics capabilities…': 'Проверка возможностей видеокарты…',
    'Reading graphics settings…': 'Чтение настроек графики…', 'Recheck graphics': 'Проверить снова',
    'Graphics are checked automatically. Recheck only if needed.': 'Графика проверяется автоматически. Повторная проверка — по желанию.',
    'Graphics ready · {adapter}': 'Графика готова · {adapter}',
    'Checking graphics automatically…': 'Автоматическая проверка графики…',
    'Checking graphics automatically… {vendor}': 'Автоматическая проверка… {vendor}',
    'Saved graphics check reused. Rechecking is optional.': 'Используется сохранённая проверка. Проверять снова необязательно.',
    'Graphics checked automatically. Results saved for next time.': 'Графика проверена автоматически. Результат сохранён.',
    'Graphics check failed. Recheck or use Compatibility mode.': 'Проверка не удалась. Повторите её или выберите режим совместимости.',
    'Use Compatibility mode on this system.': 'На этой системе используйте режим совместимости.',
    'Graphics check will resume after playing.': 'Проверка продолжится после выхода из игры.',
    'Starting…': 'Запуск…', 'Starting the game…': 'Запуск игры…', 'Opening the game window…': 'Открываем окно игры…',
    'Graphics detection failed. Use Test graphics to retry.': 'Не удалось определить возможности. Нажмите «Проверить графику».',
    'Discrete GPU': 'Дискретная видеокарта', 'Available features checked for this GPU.': 'Доступные функции проверены для этой видеокарты.',
    'Frame generation is unavailable on this configuration.': 'Генерация кадров недоступна для этой конфигурации.',
    'Ray reconstruction is unavailable on this configuration.': 'Реконструкция лучей недоступна для этой конфигурации.',
    'Reconstructs path-traced light with DLSS': 'Восстановление света трассировки с DLSS',
    '{driver} {api} · {result}': '{driver} {api} · {result}', 'Test scene rendered': 'Сцена отрисована', 'Rendering failed': 'Ошибка отрисовки',
    'Your selected configuration passed. Performance depends on your graphics settings and scene.': 'Выбранная конфигурация прошла проверку. Быстродействие зависит от настроек графики и сцены.',
    'Graphics test passed. Ready to play.': 'Графика проверена. Можно играть.',
    'Some selected features are unavailable. See the graphics check.': 'Часть функций недоступна. Подробности — в результатах проверки.',
    'Settings changed. Test this configuration before playing.': 'Настройки изменились. Проверьте конфигурацию перед запуском.',
    'Changes apply on your next launch.': 'Изменения вступят в силу при запуске игры.',
    'Testing your graphics configuration…': 'Проверка графики…', 'Testing your selected graphics configuration…': 'Проверка выбранных настроек графики…',
    'Saving graphics settings…': 'Сохранение настроек графики…', 'Graphics settings saved.': 'Настройки графики сохранены.',
    'Starting in Compatibility mode…': 'Запуск в режиме совместимости…', 'Preparing your adventure…': 'Подготовка к приключению…',
    'Game closed. Ready for your next adventure.': 'Игра закрыта. Всё готово к следующему приключению.',
    'The game closed unexpectedly. Try Compatibility mode or check Logs.': 'Игра неожиданно закрылась. Попробуйте режим совместимости или откройте журнал.',
    'Checking for updates…': 'Проверка обновлений…', 'A new release awaits': 'Доступна новая версия', 'You’re up to date': 'Установлена последняя версия',
    'Available: game {game}, launcher {launcher}. Download and install to continue.': 'Доступны: игра {game}, программа запуска {launcher}. Можно скачать и установить.',
    'You have the latest published game and launcher versions.': 'У вас последние опубликованные версии игры и программы запуска.',
    'Update available.': 'Доступно обновление.', 'You’re up to date.': 'Обновления не требуются.',
    'Preparing your update…': 'Подготовка обновления…', 'Update installed': 'Обновление установлено', 'Update installed.': 'Обновление установлено.',
    'Restart the launcher to use the new version.': 'Перезапустите программу запуска, чтобы использовать новую версию.',
    'Your next adventure is ready.': 'Всё готово к новому приключению.', 'Update installed. Restart the launcher to finish.': 'Обновление установлено. Завершите его перезапуском.',
    'Restoring the previous game version…': 'Восстановление предыдущей версии игры…', 'Previous game version restored.': 'Предыдущая версия восстановлена.',
    'Cancelling…': 'Отмена…', 'Cancelling before closing…': 'Отмена перед закрытием…', 'Operation cancelled.': 'Операция отменена.', 'Your adventure is running.': 'Игра запущена.',
    'Close the running game to change graphics settings.': 'Закройте игру, чтобы изменить настройки графики.',
    'The last graphics startup failed. Compatibility mode is available below.': 'Последний запуск графики не удался. Ниже доступен режим совместимости.',
    'Close the running game before changing settings, testing graphics or installing an update.': 'Закройте игру перед изменением настроек, проверкой графики или обновлением.',
    'The latest release has no launcher update package yet.': 'В последнем выпуске пока нет пакета обновления для программы запуска.',
    'This graphics configuration is unavailable. Adjust your settings or use Compatibility mode.': 'Эта конфигурация графики недоступна. Измените настройки или используйте режим совместимости.',
    'The game could not complete the request. Use Play in Compatibility mode or check the diagnostic logs.': 'Игра не выполнила запрос. Запустите её в режиме совместимости или откройте журнал диагностики.',
    'The graphics process ended unexpectedly. Check the diagnostic logs.': 'Процесс проверки графики неожиданно завершился. Откройте журнал диагностики.',
    'The launcher service ended unexpectedly.': 'Служба запуска неожиданно завершилась.',
    'Settings are unreadable or belong to a newer game. They were left unchanged.': 'Настройки повреждены или созданы более новой версией игры. Файл оставлен без изменений.',
    'Close the running game before saving graphics settings.': 'Закройте игру перед сохранением настроек графики.', 'Could not save graphics settings.': 'Не удалось сохранить настройки графики.',
    'No previous game version is installed.': 'Предыдущая версия игры не установлена.',
    'The update signature could not be verified.': 'Не удалось проверить подпись обновления.', 'Package is incomplete.': 'Пакет неполон.',
    'The downloaded package failed its checksum. The installed version was kept.': 'Контрольная сумма пакета не совпала. Установленная версия сохранена.',
    'The test scene did not render correctly.': 'Тестовая сцена отрисована неверно.',
    'Forward+ on Vulkan did not start; the engine selected a fallback.': 'Forward+ на Vulkan не запустился; движок выбрал запасной режим.', 'Hardware path tracing is unavailable.': 'Аппаратная трассировка путей недоступна.',
    'This build does not include NVIDIA DLSS.': 'В этой сборке нет NVIDIA DLSS.', 'This build does not include AMD FSR.': 'В этой сборке нет AMD FSR.',
    'Needs Windows and the Forward+ (Vulkan) renderer: choose it on the Graphics page under Path tracing and restart.': 'Требуются Windows и Forward+ (Vulkan). Выберите этот рендерер перед запуском.',
    'NVIDIA DLSS is not available on this GPU or driver, or its runtime could not be loaded.': 'NVIDIA DLSS недоступен на этой видеокарте или драйвере, либо его библиотека не загрузилась.',
    'DLSS Frame Generation is not available: it needs a GeForce RTX 40 series or newer GPU, a current driver and Windows hardware-accelerated GPU scheduling.': 'Генерация кадров DLSS недоступна. Нужны GeForce RTX 40 или новее, актуальный драйвер и аппаратное планирование GPU в Windows.',
    'AMD FSR is not available on this GPU or driver, or its runtime could not be loaded.': 'AMD FSR недоступен на этой видеокарте или драйвере, либо его библиотека не загрузилась.',
    'AMD FSR Frame Generation is not available on this GPU or driver.': 'Генерация кадров AMD FSR недоступна на этой видеокарте или драйвере.',
    'Choose NVIDIA DLSS upscaling first.': 'Сначала выберите NVIDIA DLSS.', 'Stopped after an error. Restart the game to try again.': 'Остановлено после ошибки. Перезапустите игру, чтобы повторить.',
    "This build's NVIDIA DLSS does not include Ray Reconstruction.": 'В этой сборке NVIDIA DLSS нет реконструкции лучей.',
    'DLSS Ray Reconstruction is not available on this GPU or driver, or its runtime could not be loaded.': 'Реконструкция лучей DLSS недоступна на этой видеокарте или драйвере, либо её библиотека не загрузилась.',
    'Switch on path-traced lighting first.': 'Сначала включите трассировку путей.',
    'Unsupported installation format.': 'Неподдерживаемый формат установки.', 'Package does not match the release metadata.': 'Пакет не соответствует описанию выпуска.',
    'Release metadata is too large.': 'Слишком большой файл описания выпуска.', 'Unsupported update format.': 'Неподдерживаемый формат обновления.',
    'Unexpected update download address.': 'Неожиданный адрес загрузки обновления.', 'Invalid update size or checksum.': 'Неверный размер или контрольная сумма обновления.',
    'Download is larger than advertised.': 'Загрузка превышает заявленный размер.', 'Too many package entries.': 'В пакете слишком много файлов.',
    'Package contains a symbolic link.': 'В пакете обнаружена символическая ссылка.', 'Expanded package is too large.': 'Распакованный пакет слишком велик.',
    'Invalid archive length.': 'Неверный размер архива.', 'Incomplete archive entry.': 'Файл в архиве неполон.',
    'Please wait for the current operation to finish.': 'Дождитесь завершения текущей операции.'
  };
  let language = 'en';
  const staticText = [], attributes = [], dynamic = new Map();
  const walker = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT);
  while (walker.nextNode()) {
    const node = walker.currentNode, source = node.textContent.trim();
    if (source in ru) staticText.push({ node, source, before: node.textContent.match(/^\s*/)[0], after: node.textContent.match(/\s*$/)[0] });
  }
  for (const node of document.querySelectorAll('[title],[aria-label]')) for (const key of ['title','aria-label']) {
    const source = node.getAttribute(key); if (source in ru) attributes.push({ node, key, source });
  }
  function t(source, parameters = {}) {
    let value = source;
    if (language === 'ru') {
      value = ru[source] || source.split('\n').map(line => ru[line] || line.split(' · ').map(part => ru[part] || part).join(' · ')).join('\n');
      value = value.replace(/^Downloading (game|launcher)(.*)$/, (_, component, tail) => 'Загрузка ' + (component === 'game' ? 'игры' : 'программы запуска') + tail)
        .replace(/^Verifying (game|launcher)…$/, (_, component) => 'Проверка ' + (component === 'game' ? 'игры' : 'программы запуска') + '…')
        .replace(/^The game did not finish its (graphics test|settings request) within 60 seconds\.$/, 'Игра не завершила запрос за 60 секунд.')
        .replace(/^Restart the game to use (.+)\.$/, 'Перезапустите игру, чтобы использовать $1.')
        .replace(/^An error occurred while sending the request\.$/, 'Не удалось отправить запрос. Проверьте подключение к интернету.')
        .replace(/^Response status code does not indicate success: (.+)\.$/, 'Сервер вернул ошибку: $1.')
        .replace(/^Could not start the launcher service: (.+)$/, 'Не удалось запустить службу: $1');
    }
    return value.replace(/\{(\w+)\}/g, (_, key) => {
      const parameter = parameters[key];
      return parameter === undefined ? '{' + key + '}' : language === 'ru' && ru[parameter] ? ru[parameter] : parameter;
    });
  }
  function text(id, source, parameters = {}) {
    dynamic.set(id, { source, parameters }); document.getElementById(id).textContent = t(source, parameters);
  }
  function render(value) {
    language = value; document.documentElement.lang = language;
    for (const item of staticText) item.node.textContent = item.before + t(item.source) + item.after;
    for (const item of attributes) item.node.setAttribute(item.key, t(item.source));
    for (const [id, item] of dynamic) document.getElementById(id).textContent = t(item.source, item.parameters);
    for (const id of ['en','ru']) document.getElementById('language-' + id).setAttribute('aria-pressed', String(id === language));
  }
  for (const id of ['en','ru']) document.getElementById('language-' + id).onclick = async () => {
    for (const button of document.querySelectorAll('.language-switch button')) button.disabled = true;
    try { render(await window.launcher.language(id)); }
    finally { for (const button of document.querySelectorAll('.language-switch button')) button.disabled = false; }
  };
  return { t, text, initialize: async () => render(await window.launcher.language()), get language() { return language; } };
})();
