; The entire compact table is protected as one per-user DPAPI value.
ID_BOOK = 143
BOOK_SLOT = 208
BOOK_BYTES = 64*BOOK_SLOT
BOOK_NAME = 74
BOOK_KEY = 140

macro book_text id, caption {
    mov eax,[ui_language]
    mov r8,[caption+rax*8]
    invoke SetDlgItemTextW,[book_dialog],id,r8
}
macro book_ask caption {
    mov eax,[ui_language]
    mov rdx,[caption+rax*8]
    invoke MessageBoxW,[book_dialog],rdx,window_title,MB_YESNO or MB_DEFBUTTON2 or MB_ICONQUESTION
    cmp eax,IDYES
    jne .handled
}

proc book_free uses rdi
    mov rdi,[book_output+8]
    test rdi,rdi
    jz .done
    mov ecx,dword [book_output]
    xor eax,eax
    rep stosb
    invoke LocalFree,[book_output+8]
    mov [book_output+8],0
.done:
    ret
endp

proc book_load uses rsi rdi rbx
    mov [book_count],0
    mov [book_size],BOOK_BYTES+4096
    invoke RegGetValueW,CURRENT_USER,settings_path,book_key,8,0,book_cipher,book_size
    cmp eax,2
    je .ok
    test eax,eax
    jnz .fail
    mov eax,[book_size]
    mov [book_input],rax
    mov [book_input+8],book_cipher
    invoke CryptUnprotectData,book_input,0,0,0,0,1,book_output
    test eax,eax
    jz .fail
    cmp dword [book_output],BOOK_BYTES
    jne .fail
    mov rsi,[book_output+8]
    lea rdi,[book_data]
    mov ecx,BOOK_BYTES/8
    rep movsq
    call book_free
    lea rbx,[book_data]
.next:
    cmp word [rbx],0
    je .ok
    mov rax,qword [own_prefix]
    cmp [rbx],rax
    jne .fail
    cmp word [rbx+72],0
    jne .fail
    cmp word [rbx+BOOK_NAME+64],0
    jne .fail
    cmp word [rbx+BOOK_KEY+64],0
    jne .fail
    lea rcx,[rbx+8]
    fastcall validate_call_hex,rcx,32
    test eax,eax
    jz .fail
    lea rcx,[rbx+BOOK_KEY]
    fastcall validate_call_hex,rcx,32
    test eax,eax
    jz .fail
    add rbx,BOOK_SLOT
    inc [book_count]
    cmp [book_count],64
    jb .next
.ok:
    mov eax,1
    ret
.fail:
    call book_free
    xor eax,eax
    ret
endp

proc book_store uses rbx
    mov [book_input],BOOK_BYTES
    mov [book_input+8],book_data
    invoke CryptProtectData,book_input,0,0,0,0,1,book_output
    test eax,eax
    jz .done
    invoke RegSetKeyValueW,CURRENT_USER,settings_path,book_key,3,[book_output+8],dword [book_output]
    mov ebx,eax
    call book_free
    xor eax,eax
    test ebx,ebx
    setz al
.done:
    ret
endp

proc book_actions uses rbx, enabled
    mov ebx,ecx
    invoke GetDlgItem,[book_dialog],306
    invoke EnableWindow,rax,ebx
    invoke GetDlgItem,[book_dialog],307
    invoke EnableWindow,rax,ebx
    invoke GetDlgItem,[book_dialog],308
    invoke EnableWindow,rax,ebx
    ret
endp

proc book_list uses rbx rsi rdi
    invoke GetDlgItemTextW,[book_dialog],314,book_query,65
    xor edi,edi
    invoke SendDlgItemMessageW,[book_dialog],301,LB_RESETCONTENT,0,0
    xor ebx,ebx
    lea rsi,[book_data]
.next:
    cmp ebx,[book_count]
    jae .done
    cmp word [book_query],0
    je .match
    lea rcx,[rsi+BOOK_NAME]
    invoke StrStrIW,rcx,book_query
    test rax,rax
    jnz .match
    invoke StrStrIW,rsi,book_query
    test rax,rax
    jz .skip
.match:
    lea r8,[rsi+BOOK_NAME]
    invoke wsprintfW,book_line,book_line_format,r8,rsi
    invoke SendDlgItemMessageW,[book_dialog],301,LB_ADDSTRING,0,book_line
    test eax,eax
    js .skip
    mov r9d,eax
    invoke SendDlgItemMessageW,[book_dialog],301,LB_SETITEMDATA,r9,rbx
    inc edi
.skip:
    inc ebx
    add rsi,BOOK_SLOT
    jmp .next
.done:
    mov eax,edi
    ret
endp

proc book_proc uses rbx rsi rdi, hwnd, event, wp, lp
    cmp edx,WM_INITDIALOG
    je .init
    cmp edx,WM_CLOSE
    je .close
    cmp edx,WM_COMMAND
    jne .ignore
    movzx eax,r8w
    cmp eax,IDCANCEL
    je .close
    cmp eax,314
    jne .list
    shr r8d,16
    cmp r8w,EN_CHANGE
    jne .ignore
    cmp [book_selected],-1
    je .filter
    invoke SetDlgItemTextW,[book_dialog],302,blank_text
    invoke SetDlgItemTextW,[book_dialog],303,blank_text
    invoke SetDlgItemTextW,[book_dialog],304,blank_text
    invoke SendDlgItemMessageW,[book_dialog],303,EM_SETREADONLY,0,0
.filter:
    mov [book_selected],-1
    fastcall book_actions,0
    call book_list
    test eax,eax
    jz .empty
    book_text 313,book_matches
    jmp .handled
.empty:
    book_text 313,book_none
    jmp .handled
.list:
    cmp eax,301
    jne .buttons
    shr r8d,16
    cmp r8w,LBN_SELCHANGE
    jne .ignore
    invoke SendDlgItemMessageW,[book_dialog],301,LB_GETCURSEL,0,0
    test eax,eax
    js .handled
    mov r9d,eax
    invoke SendDlgItemMessageW,[book_dialog],301,LB_GETITEMDATA,r9,0
    cmp eax,[book_count]
    jae .handled
    mov [book_selected],eax
    jmp .show
.buttons:
    cmp eax,305
    je .new
    cmp eax,306
    je .delete
    cmp eax,307
    je .audio
    cmp eax,308
    je .video
    cmp eax,309
    je .save
.ignore:
    xor eax,eax
    ret
.init:
    mov [book_dialog],rcx
    mov eax,[ui_language]
    invoke SetWindowTextW,[book_dialog],qword [book_header+rax*8]
    book_text 315,book_find
    invoke SendDlgItemMessageW,[book_dialog],314,EM_SETLIMITTEXT,64,0
    fastcall book_actions,0
    book_text 310,book_name
    book_text 311,id_label
    book_text 312,voice_key_label
    book_text 305,book_add
    book_text 306,book_delete
    book_text 307,audio_call_label
    book_text 308,video_call_label
    book_text 309,book_save
    book_text 2,book_done
    invoke SendDlgItemMessageW,[book_dialog],302,EM_SETLIMITTEXT,32,0
    invoke SendDlgItemMessageW,[book_dialog],303,EM_SETLIMITTEXT,256,0
    invoke SendDlgItemMessageW,[book_dialog],304,EM_SETLIMITTEXT,256,0
    call book_list
    mov [book_selected],-1
    book_text 313,book_hint
    invoke GetWindowTextW,[peer_edit],peer_buffer,257
    invoke SetDlgItemTextW,[book_dialog],303,peer_buffer
    invoke GetWindowTextW,[voice_key_edit],voice_key_text,257
    invoke SetDlgItemTextW,[book_dialog],304,voice_key_text
    call voice_clear_secret
    jmp .handled
.new:
    mov [book_selected],-1
    fastcall book_actions,0
    invoke SetDlgItemTextW,[book_dialog],314,blank_text
    invoke SendDlgItemMessageW,[book_dialog],301,LB_SETCURSEL,-1,0
    invoke SetDlgItemTextW,[book_dialog],302,blank_text
    invoke SetDlgItemTextW,[book_dialog],303,blank_text
    invoke SetDlgItemTextW,[book_dialog],304,blank_text
    invoke SendDlgItemMessageW,[book_dialog],303,EM_SETREADONLY,0,0
    book_text 313,book_hint
    invoke GetDlgItem,[book_dialog],302
    invoke SetFocus,rax
    jmp .handled
.show:
    fastcall book_actions,1
    imul ebx,[book_selected],BOOK_SLOT
    add rbx,book_data
    lea r8,[rbx+BOOK_NAME]
    invoke SetDlgItemTextW,[book_dialog],302,r8
    invoke SetDlgItemTextW,[book_dialog],303,rbx
    invoke SendDlgItemMessageW,[book_dialog],303,EM_SETREADONLY,1,0
    invoke SetDlgItemTextW,[book_dialog],304,blank_text
    book_text 313,book_existing
    jmp .handled
.save:
    lea rdi,[book_candidate]
    xor eax,eax
    mov ecx,BOOK_SLOT/8
    rep stosq
    invoke GetDlgItemTextW,[book_dialog],302,book_candidate+BOOK_NAME,33
    test eax,eax
    jz .bad
    invoke GetDlgItem,[book_dialog],303
    fastcall read_call_field,rax,peer_buffer
    cmp eax,36
    jne .bad
    mov rax,qword [own_prefix]
    cmp qword [peer_buffer],rax
    jne .bad
    fastcall validate_call_hex,peer_buffer+8,32
    test eax,eax
    jz .bad
    invoke lstrcmpW,peer_buffer,local_id
    test eax,eax
    jz .bad
    invoke lstrcpyW,book_candidate,peer_buffer
    xor ebx,ebx
    lea rsi,[book_data]
.search:
    cmp ebx,[book_count]
    jae .found
    invoke lstrcmpW,rsi,book_candidate
    test eax,eax
    jz .duplicate
    inc ebx
    add rsi,BOOK_SLOT
    jmp .search
.duplicate:
    cmp ebx,[book_selected]
    je .found
    book_text 313,book_repeat
    jmp .handled
.found:
    cmp ebx,64
    jb .key
    book_text 313,book_full
    jmp .handled
.key:
    invoke GetDlgItem,[book_dialog],304
    fastcall read_call_field,rax,voice_key_text
    test eax,eax
    jnz .validate
    cmp ebx,[book_count]
    jae .bad
    lea rdx,[rsi+BOOK_KEY]
    invoke lstrcpyW,book_candidate+BOOK_KEY,rdx
    jmp .commit
.validate:
    cmp eax,32
    jne .bad
    fastcall validate_call_hex,voice_key_text,32
    test eax,eax
    jz .bad
    invoke lstrcpyW,book_candidate+BOOK_KEY,voice_key_text
    call voice_clear_secret
    cmp ebx,[book_count]
    jae .commit
    book_ask book_replace
.commit:
    mov rdi,rsi
    lea rsi,[book_candidate]
    mov ecx,BOOK_SLOT/8
    rep movsq
    cmp ebx,[book_count]
    jb @f
    inc [book_count]
@@:
    call book_store
    test eax,eax
    jz .failed
    mov [book_selected],-1
    invoke SetDlgItemTextW,[book_dialog],314,blank_text
    call book_list
    fastcall book_actions,1
    mov [book_selected],ebx
    invoke SendDlgItemMessageW,[book_dialog],301,LB_SETCURSEL,rbx,0
    invoke SendDlgItemMessageW,[book_dialog],303,EM_SETREADONLY,1,0
    invoke SetDlgItemTextW,[book_dialog],304,blank_text
    book_text 313,book_saved
    jmp .handled
.bad:
    call voice_clear_secret
    book_text 313,book_bad
    jmp .handled
.delete:
    mov ebx,[book_selected]
    cmp ebx,[book_count]
    jae .choose
    book_ask book_confirm
    dec [book_count]
    mov ecx,[book_count]
    sub ecx,ebx
    imul ecx,BOOK_SLOT/8
    imul edi,ebx,BOOK_SLOT
    add rdi,book_data
    lea rsi,[rdi+BOOK_SLOT]
    rep movsq
    xor eax,eax
    mov ecx,BOOK_SLOT/8
    rep stosq
    call book_store
    test eax,eax
    jz .failed
    call book_list
    jmp .new
.audio:
    mov ebx,ID_AUDIO_CALL
    jmp .call
.video:
    mov ebx,ID_VIDEO_CALL
.call:
    mov eax,[book_selected]
    cmp eax,[book_count]
    jae .choose
    imul eax,BOOK_SLOT
    add rax,book_data
    mov [book_pick],rax
    invoke EndDialog,[book_dialog],rbx
    jmp .handled
.choose:
    book_text 313,book_choose
    jmp .handled
.failed:
    invoke EndDialog,[book_dialog],-1
    jmp .handled
.close:
    invoke EndDialog,[book_dialog],0
.handled:
    mov eax,1
    ret
endp

proc book_open uses rbx rdi
    cmp [voice_socket],-1
    jne .done
    invoke CreateMutexW,0,0,book_mutex
    mov [book_lock],rax
    test rax,rax
    jz .busy
    invoke WaitForSingleObject,[book_lock],0
    cmp eax,80h
    je .load
    test eax,eax
    jnz .locked
.load:
    call book_load
    test eax,eax
    jz .failed
    invoke DialogBoxParamW,[instance],10,[main_window],book_proc,0
    cmp eax,-1
    je .failed
    cmp [book_pick],0
    je .clear
    mov ebx,eax
    invoke SetWindowTextW,[peer_edit],[book_pick]
    invoke SetWindowTextW,[voice_key_edit],blank_text
    invoke SendMessageW,[main_window],WM_COMMAND,rbx,0
    jmp .clear
.failed:
    status book_error
.clear:
    mov [book_pick],0
    mov [book_dialog],0
    lea rdi,[book_candidate]
    xor eax,eax
    mov ecx,(BOOK_SLOT+BOOK_BYTES)/8
    rep stosq
    invoke ReleaseMutex,[book_lock]
    invoke CloseHandle,[book_lock]
.done:
    ret
.locked:
    invoke CloseHandle,[book_lock]
.busy:
    status book_error
    ret
endp
