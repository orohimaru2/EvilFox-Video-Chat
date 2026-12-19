align 8
book_button dq 0
book_dialog dq 0
book_pick dq 0
book_count dd 0
book_selected dd -1
book_query rw 65
bilingual book_find, 'Поиск по имени или ID', 'Search name or ID'
bilingual book_none, 'Совпадений нет. Измените запрос или нажмите «Новый».', 'No matches. Try another search or click New.'
bilingual book_matches, 'Выберите контакт в списке для звонка.', 'Choose a contact from the list to call.'
book_size dd 0
book_lock dq 0
align 8
book_input dq BOOK_BYTES, book_data
book_output dq 0,0
book_key du 'TrustedContactsV1',0
book_mutex du 'Local\EvilFoxNativeBookV1',0
bilingual book_title, 'Контакты', 'Contacts'
bilingual book_header, 'Доверенные контакты', 'Trusted contacts'
bilingual book_add, 'Новый', 'New'
bilingual book_name, 'Имя', 'Name'
bilingual book_save, 'Сохранить', 'Save'
bilingual book_delete, 'Удалить', 'Remove'
bilingual book_done, 'Закрыть', 'Close'
bilingual book_hint, 'Выберите контакт для звонка или сохраните имя, ID и общий ключ. Данные защищены профилем Windows.', 'Choose a contact to call or save a name, ID and shared key. Your Windows profile protects these details.'
bilingual book_existing, 'Для звонка ключ уже сохранён. Введите новый, только если хотите заменить его.', 'The key is saved. Enter another key only to replace it.'
bilingual book_confirm, 'Удалить этот контакт и его сохранённый ключ?', 'Remove this contact and its saved key?'
bilingual book_replace, 'Заменить сохранённый общий ключ этого контакта?', 'Replace the saved shared key for this contact?'
bilingual book_bad, 'Укажите имя, чужой ID fox- и общий ключ. После fox- и в ключе должно быть по 32 знака 0–9, a–f.', 'Enter a name, another person’s fox- ID and a shared key. Use 32 hex digits after fox- and 32 for the key.'
bilingual book_repeat, 'Такой ID уже есть. Выберите контакт в списке для изменения.', 'This ID is already saved. Select it in the list to edit.'
bilingual book_full, 'В книге уже 64 контакта.', 'The contact book already has 64 entries.'
bilingual book_error, 'Не удалось открыть или сохранить контакты. Закройте книгу в других окнах и повторите попытку.', 'Could not open or save contacts. Close the book in other windows and try again.'
bilingual book_choose, 'Сначала выберите контакт в списке.', 'Select a contact from the list first.'
bilingual book_saved, 'Контакт сохранён. Можно звонить.', 'Contact saved. Ready to call.'
book_line_format du '%s  ·  %.12s',0
align 8
book_line rw 128
book_candidate rb BOOK_SLOT
book_data rb BOOK_BYTES
book_cipher rb BOOK_BYTES+4096
