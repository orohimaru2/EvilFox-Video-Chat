align 8
dev_keys dq input_key,output_key,camera_key
dev_titles dq input_title,output_title,camera_title
dev_tests dq mic_test_label,tone_title,preview_title
dev_size dd 256
preview_active dd 0
tone_ticks dd 0
align 8
tone_handle dq 0
tone_header dq tone_samples,12800,0,0,0,0
tone_wave dw 0,702,1378,2000,2546,2993,3326,3531,3600,3531,3326,2993,2546,2000,1378,702,0,-702,-1378,-2000,-2546,-2993,-3326,-3531,-3600,-3531,-3326,-2993,-2546,-2000,-1378,-702
input_key du 'CallMicrophone',0
output_key du 'CallHeadphones',0
camera_key du 'CallCamera',0
bilingual input_title, 'Микрофон', 'Microphone'
bilingual output_title, 'Наушники и динамики', 'Headphones and speakers'
bilingual camera_title, 'Веб-камера', 'Webcam'
bilingual dev_auto, 'Автоматически', 'Automatic'
bilingual dev_absent, 'Устройство не найдено', 'Device not found'
bilingual dev_selected, 'Выбор сохранён. Запустите проверку в настройках.', 'Selection saved. Run a test in Settings.'
bilingual dev_save_error, 'Не удалось сохранить устройство.', 'Could not save device.'
bilingual tone_title, 'Воспроизвести тестовый звук', 'Play test sound'
bilingual tone_wait, 'Воспроизводится тестовый звук…', 'Playing test sound…'
bilingual tone_ok, 'Тон воспроизведён. Если звука нет, проверьте наушники.', 'Tone played. If you heard nothing, check your headphones.'
bilingual tone_error, 'Ошибка воспроизведения. Проверьте устройство.', 'Playback failed. Check your output device.'
bilingual tone_silent, 'Громкость на нуле. Прибавьте звук.', 'Volume is zero. Turn it up to test.'
bilingual preview_title, 'Проверить камеру', 'Preview camera'
bilingual preview_wait, 'Ожидание кадра…', 'Waiting for camera…'
bilingual preview_ok, 'Камера работает. Видите только вы.', 'Camera working. Only you can see this.'
bilingual preview_error, 'Нет изображения. Проверьте камеру и доступ к ней.', 'No image. Check your camera and its permissions.'
bilingual preview_stop, 'Остановить просмотр', 'Stop preview'
bilingual preview_label_local, 'Моя камера', 'My camera'
bilingual audio_custom, 'Устройства из настроек EvilFox', 'Devices selected in EvilFox'
align 8
dev_saved rb 768
dev_caps rb 256
dev_version rb 256
tone_samples rb 12800

mic_wait_ticks dd 0
bilingual mic_wait_label, 'Проверяем микрофон…', 'Testing microphone…'
bilingual mic_quiet_label, 'Нет сигнала. Скажите что-нибудь.', 'No signal. Try speaking.'
