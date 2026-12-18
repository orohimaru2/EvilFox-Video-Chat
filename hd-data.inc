align 8
camera_flip dd 1
flip_bytes dd 4
flip_key du 'FlipCameraY',0
bilingual flip_title, 'Перевернуть по вертикали', 'Flip vertically'
align 8
hd_format dd 40,640,-480
          dw 1,32
          dd 0,640*480*4,0,0,0,0
jpeg_cap dd VOICE_MAGIC
         db 7
         dq 0
jpeg_peer db 0
jpeg_show db 0
align 8
jpeg_stream dq 0
jpeg_bitmap dq 0
jpeg_canvas dq 0
jpeg_graphics dq 0
jpeg_length dd 0
jpeg_in dd 0
jpeg_parts dd 0
jpeg_width dd 0
jpeg_height dd 0
jpeg_encoder dd 0557cf401h,11d31a04h,0000739ah,2ef31ef8h
jpeg_params dq 1
            dd 01d5be4b5h,452dfa4ah,0b35ddd9ch,0ebe70551h
            dd 1,4
            dq jpeg_quality
jpeg_quality dd 75
