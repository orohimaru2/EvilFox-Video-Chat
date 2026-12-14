proc load_profile
    invoke RegGetValueW, CURRENT_USER, settings_path, nick_value, 2, 0, nickname, nick_bytes
    invoke RegGetValueW, CURRENT_USER, settings_path, hidden_value, 10h, 0, nick_hidden, hidden_bytes
    invoke RegGetValueW, CURRENT_USER, settings_path, avatar_value, 2, 0, avatar_path, avatar_bytes
    test eax, eax
    jnz .done
    cmp word [avatar_path], 0
    je .done
    cmp [gdiplus_token], 0
    je .done
    invoke GdipLoadImageFromFile, avatar_path, avatar_image
.done:
    ret
endp

proc draw_avatar uses rbx, target
    mov [target], rcx
    cmp [avatar_image], 0
    je .default_avatar
    invoke GdipCreateFromHDC, [target], avatar_graphics
    test eax, eax
    jnz .default_avatar
    invoke GdipDrawImageRectI, [avatar_graphics], [avatar_image], 583, 399, 48, 48
    mov ebx, eax
    invoke GdipDeleteGraphics, [avatar_graphics]
    test ebx, ebx
    jnz .default_avatar
    ret
.default_avatar:
    invoke SelectObject, [target], [mint_brush]
    invoke Ellipse, [target], 601, 406, 614, 419
    invoke RoundRect, [target], 594, 423, 621, 439, 10, 10
    ret
endp

proc choose_avatar uses rbx, owner
    mov [owner], rcx
    cmp [gdiplus_token], 0
    je .error
    mov [open_file+8], rcx
    mov word [avatar_path], 0
    invoke GetOpenFileNameW, open_file
    test eax, eax
    jz .done
    invoke GdipLoadImageFromFile, avatar_path, pending_image
    test eax, eax
    jnz .error
    invoke lstrlenW, avatar_path
    lea eax, [eax*2+2]
    invoke RegSetKeyValueW, CURRENT_USER, settings_path, avatar_value, 1, avatar_path, eax
    test eax, eax
    jnz .discard
    mov rbx, [avatar_image]
    test rbx, rbx
    jz @f
    invoke GdipDisposeImage, rbx
@@:
    mov rax, [pending_image]
    mov [avatar_image], rax
    status avatar_saved
    invoke InvalidateRect, [owner], 0, 1
    ret
.discard:
    invoke GdipDisposeImage, [pending_image]
.error:
    status avatar_error
.done:
    ret
endp
