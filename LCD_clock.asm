;*******ZLG7289 PARAMETERS*******
	ZLG_CS				EQU		P0.0	;/CS  of ZLG7289
	ZLG_CLK				EQU		P0.1	;CLK  of ZLG7289
	ZLG_DATA			EQU		P0.2	;DIO  of ZLG7289
	ZLG_KEY				EQU		P0.3	;/KEY of ZLG7289

	ZLG_BIT_CNT			EQU		30H	;The number of data sended
	ZLG_REC_BUF			EQU		31H	;The buffer of data sended
	ZLG_SEND_BUF		EQU		32H	;The buffer of data received
	ZLG_DECIMAL			EQU		33H	;The digit of decimal

	TAG_OF_KEYDOWN		EQU		34H	;00H:no key down   	  0FFH:a key has been pushed
	TAG_OF_REFRESH		EQU		35H	;00h:no need refresh  0FFH:to refresh	
	TAG_OF_REC          EQU 	36H
		
	DISPOAL_NUM         EQU     37H
		
    DISPOAL_0           EQU     38H
	DISPOAL_1           EQU     39H	
	DISPOAL_2           EQU     3AH
	
	REFRESH_TIME        EQU 	3BH
;*******Time buffer PARAMETERS********
	TIME_HOUR_BUFF		EQU		3CH
	TIME_MINUTE_BUFF	EQU		3DH
	TIME_SECOND_BUFF	EQU		3EH
	TIME_50MS_COUNTER	EQU		3FH
		
	LCD_CS				EQU		P0.5
	LCD_SID	        	EQU		P0.6
	LCD_SCLK			EQU		P0.7
	;*******DELAY PARAMETERS*******
;  40+
    UART_REC_DATA       EQU     41H
		
	ORG        					42H	
	UART_REC_BUF:       DS     	15

    UART_REC_STATE      EQU     53H
    UART_REC_NUM        EQU     54H

	UART_SEND_BUF       EQU     55H
    UART_REC_FLAG       EQU     56H
	
    org                         5AH		
	DEC_NUM:            DS      5 
		
	DISPOAL_COUNT       EQU     60H		
	
;*******LCD PARAMETERS*******
    LCD_COMM_BUFF		EQU		61H
	LCD_DATA_BUFF		EQU		62H
	LCD_BIT_CNT_BUFF	EQU		63H	;The number of data sended
	LCD_STRING_LENGTH	EQU		64H
	LCD_POSITION_BUFF	EQU		65H
		
	TEMP_NUM            EQU     66H
	UART_REC_CNT        EQU     67H
		
	BIT_TMP             BIT     68H
	BIT_NUM             EQU     69H ;0- 32   1-16
		
	TAG_HEAD0           EQU     6AH
		
	TAG_INQUIRY         EQU     6FH ; 0 - lux  1 - tphh
		
;*******DELAY PARAMETERS*******
	VAR_DELAY			EQU		70H	;The variable for delay function
	VAR_DELAY_1			EQU		71H
	VAR_DELAY_2			EQU		72H
	VAR_DELAY_3			EQU		73H

;=================================================
	org		0000H
	ajmp	MAIN
;*****************************************************************
	org		000BH
	jmp		interrupt_T0
;=================================================
	org		0023H
	jmp		INTERRUPT_SERIAL
	org		0030H
MAIN:
	lcall	system_initialize
	
	//lcall	display_head_string	;Display "Time"
	//lcall	display_time 		;Display initialized time

MAIN_LOOP:
    mov    a,TAG_OF_KEYDOWN
	jz     DISPLAY_LOOP
	lcall  read_key
	lcall  manage_key
	mov    TAG_OF_KEYDOWN,#0
DISPLAY_LOOP:
   ;Refresh display per second
	mov		a,TAG_OF_REFRESH
	jz		NEXT_LOOP
	lcall	refresh_screen

NEXT_LOOP:
	jmp		MAIN_LOOP
        
ret
;*****************************************************************
system_initialize:
	setb	ZLG_CS
	setb	ZLG_KEY
	setb	ZLG_DATA
	lcall	delay_500MS

	;Initialize ZLG7289
	mov		ZLG_SEND_BUF,#10100100B		
	lcall	zlg_send
	setb	ZLG_CS				;Set standby mode

	;Initialize LCD
	lcall init_lcd

	;Initialize all var
	mov		TIME_HOUR_BUFF,	 	#12H
	mov		TIME_MINUTE_BUFF,	#00H
	mov		TIME_SECOND_BUFF,	#00H
	mov		TIME_50MS_COUNTER,	#00H

	mov		TAG_OF_KEYDOWN,		#00H	;No key has been pushed
	mov		TAG_OF_REFRESH,		#00H     ;No need to refresh
    mov 	REFRESH_TIME,		#1

	mov     UART_REC_STATE,   #0      ; Clear receive state
	mov     UART_REC_CNT,     #0      ; Clear receive counter  
	mov     UART_REC_FLAG,    #0      ; Clear receive flag
	mov     UART_REC_DATA,    #0      ; Clear receive data
	mov     UART_REC_NUM,     #0      ; Clear receive number
	mov     TAG_INQUIRY,      #1
	; 可选：清零接收缓冲区
	mov     r0, #UART_REC_BUF
	mov     r1, #15
CLEAR_BUF_LOOP:
	mov     @r0, #0
	inc     r0
	djnz    r1, CLEAR_BUF_LOOP

	mov     r0, #DEC_NUM
	mov     r1, #5
CLEAR_NUM_LOOP:
	mov     @r0, #0
	inc     r0
	djnz    r1, CLEAR_NUM_LOOP
	/*Initialize T0*/
	mov      SCON,				#50H
	
	mov	     TMOD,				#21H
	mov      TH1,				#0FDH
	mov 	 TL1,				#0FDH
	
	clr		 ET1
	setb 	 TR1	
	setb     ES
	
	mov		 TH0,				#3CH	;50ms,load number
	mov		 TL0,				#0B0H
	
	setb	 TR0		;Start T0
	setb	 ET0		;Enable T0 inerrupt
	setb	 EA		;Enable interrupt	
	
	clr      TI
	
	mov   	 UART_SEND_BUF,#0A5H
	lcall 	 UART_SEND
	mov   	 UART_SEND_BUF,#00H
	lcall 	 UART_SEND
	mov   	 UART_SEND_BUF,#0A5H
	lcall 	 UART_SEND
ret
;=============================================
interrupt_T0:
	push	acc		    ;Pay attention to here
	push	psw

	mov		TH0,#03CH	;50ms,load number
	mov		TL0,#0B0H

    jb		ZLG_KEY,LAB_TREAT_TIME	;Test for key
	;If any key down
	lcall	read_key
	mov		TAG_OF_KEYDOWN,#0FFH	;A key has been pushed

LAB_TREAT_TIME:
	call	treat_time
	
INTERRUPT_T0_EXIT:	
	pop		psw
	pop		acc

reti
;----------------串口------------------
UART_SEND:
		mov		SBUF,UART_SEND_BUF
		jnb		TI,$
		clr		TI
ret

INTERRUPT_SERIAL:
;No data to receive,then exit
		push	acc		    ;Pay attention to here
		mov     TEMP_NUM,r1
		push	psw  
        
		jnb		RI,INTERRUPT_SERIAL_EXIT	;Receive data, 1 byte
		clr		RI
		
		mov     r1,#UART_REC_BUF
		mov     a,UART_REC_CNT
		add     a,r1
		mov     r1,a
		
		mov		UART_REC_DATA,SBUF
		mov     a,UART_REC_STATE     
;;;-----------0----------------
		cjne    a,#0,UART_REC_STATE_1
		mov     a,UART_REC_DATA
		cjne    a,#05AH,INTERRUPT_SERIAL_EXIT
		inc     UART_REC_STATE
//		mov     r1,#UART_REC_BUF
		mov     @r1 , UART_REC_DATA  
		inc     UART_REC_CNT
		jmp     INTERRUPT_SERIAL_EXIT
UART_REC_STATE_1:
		cjne    a,#1,UART_REC_STATE_2
		mov     a,UART_REC_DATA
		cjne    a,#05AH,UART_REC_STATE_1_else
		inc     UART_REC_STATE	
        mov     @r1,UART_REC_DATA 
		inc     UART_REC_CNT
        jmp     INTERRUPT_SERIAL_EXIT
UART_REC_STATE_1_else:
        mov     UART_REC_STATE,#0
		mov     UART_REC_CNT,#0
	    jmp     INTERRUPT_SERIAL_EXIT	
UART_REC_STATE_2:
        cjne    a,#2,UART_REC_STATE_3
        inc     UART_REC_STATE
        mov     @r1,UART_REC_DATA
		inc     UART_REC_CNT
        jmp     INTERRUPT_SERIAL_EXIT
UART_REC_STATE_3:
		 cjne    a,#3,UART_REC_STATE_4
		 mov     UART_REC_NUM ,UART_REC_DATA
		 inc     UART_REC_STATE
		 		
		 mov     @r1,UART_REC_DATA	
		 inc     UART_REC_CNT
		 jmp     INTERRUPT_SERIAL_EXIT	
UART_REC_STATE_4:   
		 cjne    a,#4,UART_REC_STATE_5
		 
		 mov     @R1,UART_REC_DATA	 
		 inc     UART_REC_CNT
		 dec     UART_REC_NUM
		 mov     a,UART_REC_NUM
		 jnz     INTERRUPT_SERIAL_EXIT
		 inc     UART_REC_STATE
		 jmp     INTERRUPT_SERIAL_EXIT
UART_REC_STATE_5:
		cjne    a,#5,INTERRUPT_SERIAL_EXIT
		mov     UART_REC_CNT,#0
		mov     @R1,UART_REC_DATA
		mov     UART_REC_STATE,#0
		mov    	UART_REC_FLAG,#1
INTERRUPT_SERIAL_EXIT:
			
		pop		psw
		mov     r1,TEMP_NUM
		pop		acc
reti
;---------------------------------
INQUIRY_TPHH:
      mov 		UART_REC_STATE,#0
      mov  		UART_REC_FLAG,#0
	   
      mov  		UART_SEND_BUF,#0A5H
      lcall	 	UART_SEND
      mov  		UART_SEND_BUF,#52H
      lcall 	UART_SEND
      mov   	UART_SEND_BUF,#0F7H
      lcall 	UART_SEND
   	    
INQUIRY_TPHH_WAIT:
	  mov   	a,UART_REC_FLAG
	  cjne  	a,#1,INQUIRY_TPHH_WAIT
	  
;	  mov       r1,#UART_REC_BUF + 13	
;	  mov       a,@r1
;	  addc      a,#81
;	  mov       @r1,a
;	  jc        INQUIRY_H_MODIFY	  
	  jmp       INQUIRY_TPHH_MAIN
;----------------------------------------
;----------------------------------------
INQUIRY_T_PD_ELSE:
      dec       r1
	  mov       a,@r1
	  cpl       a
	  inc       a
	  mov       @r1,a
	  jmp   INQUIRY_T_PD_JMP
INQUIRY_T_PD:
    mov         LCD_DATA_BUFF,#2DH  //  '-'
	lcall	    lcd_write_data	
	inc         r1
	mov         a,@r1
	cpl         a
	clr         c
	addc        a,#01H
	mov         @r1,a
	jc          INQUIRY_T_PD_ELSE
	dec         r1
	mov         a,@r1
	cpl         a
	mov         @r1,a
    jmp         INQUIRY_T_PD_JMP
INQUIRY_TPHH_MAIN:
/*
     mov       r1,#UART_REC_BUF + 4
     mov       @r1 , #00h
	 inc       r1
	 mov       @r1 , #003h
*/
	  mov       TAG_HEAD0,#0	  
	  mov   	LCD_COMM_BUFF,#80H   //set  cursor
	  lcall 	LCD_WRITE_COMM 	  	 
	  mov       LCD_DATA_BUFF,#54H  //  'T'
	  lcall	    lcd_write_data	  
	  mov       LCD_DATA_BUFF,#3AH  //  ':'
	  lcall	    lcd_write_data	

      mov   	r1,#UART_REC_BUF + 4
	  mov       a,@r1
	  clr       c
	  rlc       a
	  jc        INQUIRY_T_PD
	  clr       c
	  rrc       a
	  mov       @r1,a
INQUIRY_T_PD_JMP:
	  lcall 	BIN16_TO_DEC_NUM
	  
	  call      DATA_NUM_DIS    
	  mov       LCD_DATA_BUFF,#2EH  //  '.'
	  lcall	    lcd_write_data  
	  mov       r1,#DEC_NUM+4       //  smallnum
	  mov        a,@r1
      mov        b,#16
	  div        ab
	  mov        r3,a
	  mov        r4,b	  
	 mov 		LCD_DATA_BUFF,r3
	 anl		LCD_DATA_BUFF,#0FH
	 orl        LCD_DATA_BUFF,#30H
	 lcall	    lcd_write_data
	 mov 		LCD_DATA_BUFF,r4
	 anl		LCD_DATA_BUFF,#0FH
	 orl        LCD_DATA_BUFF,#30H
	 lcall	    lcd_write_data
	 ;---------sign------
	  mov       LCD_DATA_BUFF,#60H  //  '`'
	  lcall	    lcd_write_data	  
	  mov       LCD_DATA_BUFF,#43H  //  'C'
	  lcall	    lcd_write_data	  
;---------------------------------------------	  
	   mov   	r1,#UART_REC_BUF + 6
	  lcall 	BIN32_TO_DEC_NUM
	  mov       TAG_HEAD0,#0	  
	  mov   	LCD_COMM_BUFF,#90H   //set  cursor
	  lcall 	LCD_WRITE_COMM 	  	 
	  mov       LCD_DATA_BUFF,#50H  //  'P'
	  lcall	    lcd_write_data	  
	  mov       LCD_DATA_BUFF,#3AH  //  ':'
	  lcall	    lcd_write_data	
	  call      DATA_NUM_DIS    
	  mov       LCD_DATA_BUFF,#2EH  //  '.'
	  lcall	    lcd_write_data  
	  mov       r1,#DEC_NUM+4       //  smallnum
	  mov        a,@r1
      mov        b,#16
	  div        ab
	  mov        r3,a
	  mov        r4,b	  
	 mov 		LCD_DATA_BUFF,r3
	 anl		LCD_DATA_BUFF,#0FH
	 orl        LCD_DATA_BUFF,#30H
	 lcall	    lcd_write_data
	 mov 		LCD_DATA_BUFF,r4
	 anl		LCD_DATA_BUFF,#0FH
	 orl        LCD_DATA_BUFF,#30H
	 lcall	    lcd_write_data
	 ;---------sign------
	  mov       LCD_DATA_BUFF,#50H  //  'P'
	  lcall	    lcd_write_data	  
	  mov       LCD_DATA_BUFF,#61H  //  'a'
	  lcall	    lcd_write_data	  
;--------------------------------------	  
	   mov   	r1,#UART_REC_BUF + 10
	  lcall 	BIN16_TO_DEC_NUM
	  mov       TAG_HEAD0,#0	  
	  mov   	LCD_COMM_BUFF,#88H   //set  cursor
	  lcall 	LCD_WRITE_COMM 	  	 
	  mov       LCD_DATA_BUFF,#48H  //  'H'
	  lcall	    lcd_write_data	  
	  mov       LCD_DATA_BUFF,#75H  //  'u'
	  lcall	    lcd_write_data	  
	  mov       LCD_DATA_BUFF,#6DH  //  'm'
	  lcall	    lcd_write_data  
	  mov       LCD_DATA_BUFF,#3AH  //  ':'
	  lcall	    lcd_write_data	
	  call      DATA_NUM_DIS    
	  mov       LCD_DATA_BUFF,#2EH  //  '.'
	  lcall	    lcd_write_data  
	  mov       r1,#DEC_NUM+4       //  smallnum
	  mov        a,@r1
      mov        b,#16
	  div        ab
	  mov        r3,a
	  mov        r4,b	  
	 mov 		LCD_DATA_BUFF,r3
	 anl		LCD_DATA_BUFF,#0FH
	 orl        LCD_DATA_BUFF,#30H
	 lcall	    lcd_write_data
	 mov 		LCD_DATA_BUFF,r4
	 anl		LCD_DATA_BUFF,#0FH
	 orl        LCD_DATA_BUFF,#30H
	 lcall	    lcd_write_data
	 ;---------sign------
	  mov       LCD_DATA_BUFF,#25H  //  '%'
	  lcall	    lcd_write_data	  
;---------------------------------	
	   mov   	LCD_COMM_BUFF,#98H   //set  cursor
	  lcall 	LCD_WRITE_COMM 	  	 
	  mov       LCD_DATA_BUFF,#48H  //  'H'
	  lcall	    lcd_write_data	  
	  mov       LCD_DATA_BUFF,#3AH  //  ':'
	  lcall	    lcd_write_data

	  mov       r1,#UART_REC_BUF + 13	
	  mov       a,@r1
	  addc      a,#81
	  mov       @r1,a
	  jc        INQUIRY_H_MODIFY
INQUIRY_H_PD_JMP1:
	  mov   	r1,#UART_REC_BUF + 12
	  mov       a,@r1
	  clr       c
	  rlc       a
	  jc        INQUIRY_H_PD
	  clr       c
	  rrc       a
	  mov       @r1,a
INQUIRY_H_PD_JMP:	
	  lcall 	BIN16_TO_DEC_NUM
	  
	  mov       TAG_HEAD0,#0	  
	  call      DATA_NUM_DIS   
	  
	  mov       r1,#DEC_NUM+4       
	  mov        a,@r1
      mov        b,#16
	  div        ab
	  mov        r3,a
	  mov        r4,b	  
	 mov 		LCD_DATA_BUFF,r3
	 anl		LCD_DATA_BUFF,#0FH
	 orl        LCD_DATA_BUFF,#30H
	 lcall	    lcd_write_data
	 mov 		LCD_DATA_BUFF,r4
	 anl		LCD_DATA_BUFF,#0FH
	 orl        LCD_DATA_BUFF,#30H
	 lcall	    lcd_write_data
	 ;---------sign------
	  mov       LCD_DATA_BUFF,#6DH  //  'm'
	  lcall	    lcd_write_data	
INQUIRY_TPHH_OUT:
ret
INQUIRY_H_MODIFY:
     dec       r1
	 mov       a,@r1
	 inc       a
	 mov       @r1,a
     jmp       INQUIRY_H_PD_JMP1
INQUIRY_H_PD_ELSE:
      dec       r1
	  mov       a,@r1
	  cpl       a
	  inc       a
	  mov       @r1,a
	  jmp       INQUIRY_H_PD_JMP
INQUIRY_H_PD:
    mov         LCD_DATA_BUFF,#2DH  //  '-'
	lcall	    lcd_write_data	
	inc         r1
	mov         a,@r1
	cpl         a
	clr         c
	addc        a,#01H
	mov         @r1,a
	jc          INQUIRY_H_PD_ELSE
	dec         r1
	mov         a,@r1
	cpl         a
	mov         @r1,a
    jmp         INQUIRY_H_PD_JMP

;---------------------------------
INQUIRY_LUX:
      mov 		UART_REC_STATE,#0
      mov  		UART_REC_FLAG,#0
	   
      mov  		UART_SEND_BUF,#0A5H
      lcall	 	UART_SEND
      mov  		UART_SEND_BUF,#51H
      lcall 	UART_SEND
      mov   	UART_SEND_BUF,#0F6H
      lcall 	UART_SEND
   	    
INQUIRY_LUX_WAIT:
	  mov   	a,UART_REC_FLAG
	  cjne  	a,#1,INQUIRY_LUX_WAIT

      mov   	r1,#UART_REC_BUF + 4
	  lcall 	BIN32_TO_DEC_NUM
	  mov       TAG_HEAD0,#0
	  
	  mov   	LCD_COMM_BUFF,#90H
	  lcall 	LCD_WRITE_COMM 	  
	  mov       LCD_DATA_BUFF,#4CH  //  'L'
	  lcall	    lcd_write_data	  
	  mov       LCD_DATA_BUFF,#75H  //  'u'
	  lcall	    lcd_write_data	  
	  mov       LCD_DATA_BUFF,#78H  //  'x'
	  lcall	    lcd_write_data	
	  mov       LCD_DATA_BUFF,#3AH  //  ':'
	  lcall	    lcd_write_data	
	  call      DATA_NUM_DIS  
	  
	  mov       LCD_DATA_BUFF,#2EH  //  '.'
	  lcall	    lcd_write_data
	  
	  mov       r1,#DEC_NUM+4
	  mov        a,@r1
      mov        b,#16
	  div        ab
	  mov        r3,a
	  mov        r4,b	  
	 mov 		LCD_DATA_BUFF,r3
	 anl		LCD_DATA_BUFF,#0FH
	 orl        LCD_DATA_BUFF,#30H
	 lcall	    lcd_write_data
	 mov 		LCD_DATA_BUFF,r4
	 anl		LCD_DATA_BUFF,#0FH
	 orl        LCD_DATA_BUFF,#30H
	 lcall	    lcd_write_data
	 
	  mov       LCD_DATA_BUFF,#6CH  //  'l'
	  lcall	    lcd_write_data	  
	  mov       LCD_DATA_BUFF,#75H  //  'u'
	  lcall	    lcd_write_data	  
	  mov       LCD_DATA_BUFF,#78H  //  'x'
	  lcall	    lcd_write_data
INQUIRY_LUX_OUT:
ret

DATA_NUM_DIS:
     mov        a,BIT_NUM
	 jz         DATA_NUM_DIS0
	 mov        r1,#DEC_NUM+2
	 mov        r2,#2
	 jmp        DATA_NUM_MAIN
DATA_NUM_DIS0:
     mov        r1,#DEC_NUM
	 mov        r2,#4
DATA_NUM_MAIN:
     mov        a,@r1
	 mov        b,#16
	 div        ab
	 mov        r3,a
	 mov        r4,b
	 mov        a,TAG_HEAD0
	 cjne       a,#1,DATA_NUM_ELSE
	 mov 		LCD_DATA_BUFF,r3
	 anl		LCD_DATA_BUFF,#0FH
	 orl        LCD_DATA_BUFF,#30H
	 lcall	    lcd_write_data
	 mov 		LCD_DATA_BUFF,r4
	 anl		LCD_DATA_BUFF,#0FH
	 orl        LCD_DATA_BUFF,#30H
	 lcall	    lcd_write_data
     jmp        DATA_NUM_NEXT
DATA_NUM_ELSE:
     mov        a,r3
	 jz         DATA_NUM_ELSE_1
	 mov 		LCD_DATA_BUFF,r3
	 anl		LCD_DATA_BUFF,#0FH
	 orl        LCD_DATA_BUFF,#30H
	 lcall	    lcd_write_data
	 mov        TAG_HEAD0,#1
DATA_NUM_ELSE_1:	 
	 mov        a,TAG_HEAD0
	 jz         DATA_NUM_ELSE_2
	 mov 		LCD_DATA_BUFF,r4
	 anl		LCD_DATA_BUFF,#0FH
	 orl        LCD_DATA_BUFF,#30H
	 lcall	    lcd_write_data
	 mov        TAG_HEAD0,#1
	 jmp        DATA_NUM_NEXT
DATA_NUM_ELSE_2:
     mov        a,r4
	 jz         DATA_NUM_NEXT
	 mov 		LCD_DATA_BUFF,r4
	 anl		LCD_DATA_BUFF,#0FH
	 orl        LCD_DATA_BUFF,#30H
	 lcall	    lcd_write_data
	 mov        TAG_HEAD0,#1
DATA_NUM_NEXT:	 
     inc        r1
     djnz       r2,DATA_NUM_MAIN
     mov        a,TAG_HEAD0
     cjne       a,#0,DATA_NUM_GO
     mov        LCD_DATA_BUFF,#30H
     lcall      lcd_write_data
DATA_NUM_GO:
ret
/*
      -^-   address->r1  outside of function by done
*/
BIN32_TO_DEC_NUM:
      mov       BIT_NUM,#0
	  mov   	r0,#DEC_NUM
	  mov   	r6,#5
CLEAR_DEC_LOOP:
	  mov   	@r0,#0
	  inc   	r0
	  djnz  	r6,CLEAR_DEC_LOOP
	  
	  mov       a,@r1
	  mov   	r2,a
	  inc   	r1
	  mov       a,@r1
	  mov   	r3,a
	  inc   	r1
	  mov       a,@r1
	  mov   	r4,a
	  inc   	r1
	  mov       a,@r1
	  mov   	r5,a

	  mov   	DISPOAL_NUM,#32
BIN32_SHIFT_LOOP:
	  lcall 	BCD_ADJUST

	  clr   	c
	  mov   	a,r5
	  rlc   	a
	  mov   	r5,a
	  mov   	a,r4
	  rlc   	a
	  mov   	r4,a
	  mov   	a,r3
	  rlc   	a
	  mov   	r3,a
	  mov   	a,r2
	  rlc   	a
	  mov   	r2,a

	  mov   	BIT_TMP,c

	  mov   	r0,#DEC_NUM+4
	  mov   	r6,#5
	  mov   	c,BIT_TMP
BCD_SHIFT_DEC_LOOP:
	  mov   	a,@r0
	  rlc   	a
	  mov   	@r0,a
	  dec   	r0
	  djnz  	r6,BCD_SHIFT_DEC_LOOP

	  djnz  	DISPOAL_NUM,BIN32_SHIFT_LOOP
ret

BCD_ADJUST:
      mov       a,BIT_NUM
	  jnz       BCD_ADJUST_16
	  mov   	r0,#DEC_NUM
	  mov   	r6,#5
	  jmp       BCD_ADJUST_LOOP
BCD_ADJUST_16:	
	  mov   	r0,#DEC_NUM+2
	  mov   	r6,#3
BCD_ADJUST_LOOP:
	  mov   	a,@r0
	  mov   	DISPOAL_0,a

	  mov   	a,DISPOAL_0
	  swap  	a
	  anl   	a,#0FH
	  mov   	DISPOAL_1,a
	  clr   	c
	  mov   	a,DISPOAL_1
	  subb  	a,#5
	  jc    	BCD_HIGH_OK
	  mov   	a,@r0
	  add   	a,#30H
	  mov   	@r0,a
BCD_HIGH_OK:
	  mov   	a,DISPOAL_0
	  anl   	a,#0FH
	  mov   	DISPOAL_1,a
	  clr   	c
	  mov   	a,DISPOAL_1
	  subb  	a,#5
	  jc    	BCD_LOW_OK
	  mov   	a,@r0
	  add   	a,#03H
	  mov   	@r0,a
BCD_LOW_OK:
	  inc   	r0
	  djnz  	r6,BCD_ADJUST_LOOP
ret

BIN16_TO_DEC_NUM:
      mov       BIT_NUM,#1
	  mov   	r0,#DEC_NUM+2
	  mov   	r6,#3
CLEAR_DEC_LOOP16:
	  mov   	@r0,#0
	  inc   	r0
	  djnz  	r6,CLEAR_DEC_LOOP16
	  
	  mov       a,@r1
	  mov   	r2,a
	  inc   	r1
	  mov       a,@r1
	  mov   	r3,a

	  mov   	DISPOAL_NUM,#16
BIN16_SHIFT_LOOP:
	  lcall 	BCD_ADJUST

	  clr   	c
	  mov   	a,r3
	  rlc   	a
	  mov   	r3,a
	  mov   	a,r2
	  rlc   	a
	  mov   	r2,a

	  mov   	BIT_TMP,c

	  mov   	r0,#DEC_NUM+4
	  mov   	r6,#3
	  mov   	c,BIT_TMP
BCD_SHIFT_DEC_LOOP16:
	  mov   	a,@r0
	  rlc   	a
	  mov   	@r0,a
	  dec   	r0
	  djnz  	r6,BCD_SHIFT_DEC_LOOP16

	  djnz  	DISPOAL_NUM,BIN16_SHIFT_LOOP
ret

;*****************************************************************
init_lcd:

	mov		LCD_COMM_BUFF,#00000001B	;CLEAR DISPLAY
	lcall	lcd_write_comm

	mov		LCD_COMM_BUFF,#00110000B	;FUNCTION SETTING
	lcall	lcd_write_comm

	mov		LCD_COMM_BUFF,#00000010B	;DDRAM SET TO '00H'
	lcall	lcd_write_comm

	mov		LCD_COMM_BUFF,#00000100B	;
	lcall	lcd_write_comm

	mov		LCD_COMM_BUFF,#00001100B	;DISPLAY ON
	lcall	lcd_write_comm

	lcall	 clear_screen			;CLEARING SCREEN and set ddream address to 0

ret
;*****************************************************************
clear_screen:
	mov		LCD_COMM_BUFF,#00000001B	;CLEARING SCREEN
	lcall	lcd_write_comm

	mov		LCD_COMM_BUFF,#10000000B	;SET DDRAM ADDRESS
	lcall	lcd_write_comm
ret
;*****************************************************************
refresh_screen:
    lcall	 clear_screen
	mov      a,TAG_INQUIRY
	jnz		refresh_screen_tphh
	call    INQUIRY_LUX
	jmp     refresh_screen_main
refresh_screen_tphh:
	call   	INQUIRY_TPHH
refresh_screen_main:	
    call   	DELAY1
/*	
	mov   	LCD_COMM_BUFF,#9BH   //set  cursor
	lcall 	LCD_WRITE_COMM 
    mov    r1,#UART_REC_BUF + 12	
	mov    a,@r1
	call   DIS_HEX_NUM
	inc    r1	   
	mov    a,@r1
	call   DIS_HEX_NUM
*/	
	
	call    delay_500MS
	mov     TAG_OF_REFRESH,#00

	//jmp    $
ret
;*****************************************************************
DIS_HEX_NUM:
   mov    	b,#16
   div   	ab
   mov      r4,b
   mov      r2,#0
   mov      r3,#0
   
   cjne     r4,#9,B_NOT_EQUAL
   jmp      A_MODIFY
B_NOT_EQUAL:
   jnc  	B_NEED_MODIF   
   jc   	A_MODIFY
B_NEED_MODIF:
   mov   	r1,a
   mov   	a,r4
   add   	a,#7
   mov   	r4,a
   mov   	a,r1 
   inc   	r3
A_MODIFY:
   cjne     a,#9,A_NOT_EQUAL
   jmp      DIS_HEX_NUM_MAIN
A_NOT_EQUAL:
   jnc  	A_NEED_MODIF   
   jc   	DIS_HEX_NUM_MAIN
A_NEED_MODIF:
   add   	a,#7
   inc   	r2
DIS_HEX_NUM_MAIN:
   mov 	    LCD_DATA_BUFF,a
   anl		LCD_DATA_BUFF,#0FH
   mov      a,r2
   jz       A_NEED_NM
   orl		LCD_DATA_BUFF,#40H
   jmp      A_GO
A_NEED_NM:
   orl		LCD_DATA_BUFF,#30H
A_GO:  
   lcall 	LCD_WRITE_DATA
   
   mov 		LCD_DATA_BUFF,r4
   anl		LCD_DATA_BUFF,#0FH
   mov      a,r3
   jz       B_NEED_NM
   orl		LCD_DATA_BUFF,#40H
   jmp      B_GO
B_NEED_NM:
	orl		LCD_DATA_BUFF,#30H
B_GO:
   lcall 	LCD_WRITE_DATA

   lcall    delay_lcd_wait
ret
;****************************************
treat_time:
;The number of 50ms add 1

	inc		TIME_50MS_COUNTER

	mov		a, TIME_50MS_COUNTER
	cjne	a,#20,TREAT_TIME_EXIT 		; 20*50	ms	=	1s	
	mov		a,TIME_SECOND_BUFF
	inc		a
	da		a
	mov		TIME_SECOND_BUFF,a
	mov		TIME_50MS_COUNTER,#00H

    mov 	a,REFRESH_TIME
	cjne 	a,#0,  refresh_time_dec
	mov 	REFRESH_TIME,#3
	mov		TAG_OF_REFRESH,#0FFH
refresh_time_dec:
    dec 	REFRESH_TIME	
   
	mov		a, TIME_SECOND_BUFF
	cjne	a,#60H,TREAT_TIME_EXIT  	;60	s=	1min
	mov		a,TIME_MINUTE_BUFF
	inc		a
	da		a
	mov		TIME_MINUTE_BUFF,a
	mov		TIME_SECOND_BUFF,#00H

	mov		a,TIME_MINUTE_BUFF
	cjne	a,#60H,TREAT_TIME_EXIT 		;60min=1h
	mov		a,TIME_HOUR_BUFF
	inc		a
	da		a
	mov		TIME_HOUR_BUFF,a
	mov		TIME_MINUTE_BUFF,#00H

	mov		a,TIME_HOUR_BUFF
	cjne	a,#24H,TREAT_TIME_EXIT 		;If hour=24 then to 0
	mov		TIME_HOUR_BUFF,#00H

TREAT_TIME_EXIT:
ret
;*****************************************************************
display_time:
	push	acc
	;Set position
	mov	    LCD_COMM_BUFF,#089H
	lcall	lcd_write_comm
	
	;Display hour
	mov	a,TIME_HOUR_BUFF
	swap	a
	mov	LCD_DATA_BUFF,a
	anl	LCD_DATA_BUFF,#0FH
	orl	LCD_DATA_BUFF,#30H
	lcall	lcd_write_data

	mov	LCD_DATA_BUFF,TIME_HOUR_BUFF
	anl	LCD_DATA_BUFF,#0FH
	orl	LCD_DATA_BUFF,#30H
	lcall	lcd_write_data

	;Display ':'
	mov	LCD_DATA_BUFF,#3AH
	lcall	lcd_write_data

	;Display minute
	mov	a,TIME_MINUTE_BUFF
	swap	a
	mov	LCD_DATA_BUFF,a
	anl	LCD_DATA_BUFF,#0FH
	orl	LCD_DATA_BUFF,#30H
	lcall	lcd_write_data

	mov	LCD_DATA_BUFF,TIME_MINUTE_BUFF
	anl	LCD_DATA_BUFF,#0FH
	orl	LCD_DATA_BUFF,#30H
	lcall	lcd_write_data

	;Display ':'
	mov	LCD_DATA_BUFF,#3AH
	lcall	lcd_write_data

	;Display second
	mov	a,TIME_SECOND_BUFF
	swap	a
	mov	LCD_DATA_BUFF,a
	anl	LCD_DATA_BUFF,#0FH
	orl	LCD_DATA_BUFF,#30H
	lcall	lcd_write_data

	mov	LCD_DATA_BUFF,TIME_SECOND_BUFF
	anl	LCD_DATA_BUFF,#0FH
	orl	LCD_DATA_BUFF,#30H
	lcall	lcd_write_data

	pop	acc
ret
;****************************************************
display_head_string:
	;Display string of "TIME:"
	mov	LCD_COMM_BUFF,#090H
	lcall	lcd_write_comm

	mov	LCD_STRING_LENGTH,#5
	mov	DPTR,#TAB_STR_TIME
	lcall	display_string  
ret
;****************************************************
read_key:
	mov		ZLG_SEND_BUF,#00010101B		;Send the command of reading keyboard
	lcall	zlg_send
	lcall	zlg_receive			;Read the data of keyboard
	setb	ZLG_CS				;Set standby mode
ret
;*****************************************************************
/*Do some operation for different key*/
manage_key:
	mov	    r7,ZLG_REC_BUF
	cjne    r7,#15,MANAGE_KEY_EXIT
	mov     a,TAG_INQUIRY
	cjne    a,#1,manage_key_15_else
	mov     TAG_INQUIRY,#0
	jmp     MANAGE_KEY_EXIT
manage_key_15_else:
    mov     TAG_INQUIRY,#1
/*	
	cjne	r7,#6,MANAGE_KEY_RUN  	;Key 6 for pause
	clr	    tr0
	jmp	    MANAGE_KEY_EXIT	

MANAGE_KEY_RUN:
	cjne	r7,#7,MANAGE_KEY_EXIT  	;key 7 for run
	setb	tr0
	jmp	MANAGE_KEY_EXIT
*/
MANAGE_KEY_EXIT:
	mov	TAG_OF_KEYDOWN,#00H	;Clear the tag of key
	mov TAG_OF_REFRESH,#0FFH
ret
;*****************************************************************
;Send a byte to MCU with higer bit first
zlg_send:
	mov	ZLG_BIT_CNT,#8		;Set the number of data sended
	clr	ZLG_CS			;Set set ZLG7289 ready,T1
	lcall	delay_50;T1

ZLG_SEND_LP:
	;Send a bit
	mov	acc,ZLG_SEND_BUF
	rlc	a
	mov	ZLG_SEND_BUF,acc
	mov	ZLG_DATA,c
	nop				;Wait for data to ready
	nop

	setb	ZLG_CLK			;T2
	lcall	delay_8
	clr	ZLG_CLK			;T3
	lcall	delay_8
	
	djnz	ZLG_BIT_CNT,ZLG_SEND_LP	;Loop to next bit

	clr	ZLG_DATA

	ret
;*****************************************************************
;Receive a byte to ZLG7289 with higer bit first
zlg_receive:
	mov	ZLG_BIT_CNT,#8		;Set the number of data received
	clr	ZLG_CS			;Set set ZLG7289 ready,T1
	lcall	delay_50

ZLG_REC_LP:
	;Receive a bit
	setb	ZLG_CLK			;T2
	lcall	delay_8

	mov	c,ZLG_DATA
	mov	acc,ZLG_REC_BUF
	rlc	a
	mov	ZLG_REC_BUF,acc

	clr	ZLG_CLK			;T3
	lcall	delay_8

	djnz	ZLG_BIT_CNT,ZLG_REC_LP	;Loop to next bit

	clr		ZLG_DATA

	ret
;===============================================
/*
Function:Write command to lcd
*/
lcd_write_comm:
	push	acc
	push	psw

	lcall	delay_lcd_wait		;INSTEAD OF CHECKING BF STATE

	setb	LCD_CS

	;Write the 1th byte
	mov	LCD_BIT_CNT_BUFF,#08H
	mov	a,#11111000B
LCD_COMM1:		          	
	clr	c
	rlc	a
	clr	LCD_SCLK
	mov	LCD_SID,c
	setb	LCD_SCLK
	djnz	LCD_BIT_CNT_BUFF,LCD_COMM1

	;Write the 2th byte
	mov	a,LCD_COMM_BUFF
	anl	a,#0F0H
	mov	LCD_BIT_CNT_BUFF,#8
LCD_COMM2:
	clr	c
	rlc	a
	clr	LCD_SCLK
	mov	LCD_SID,C
	setb	LCD_SCLK
	djnz	LCD_BIT_CNT_BUFF,LCD_COMM2

	;Write the 3th byte
	mov	a,LCD_COMM_BUFF
	swap	a
	anl	a,#0F0H
	mov	LCD_BIT_CNT_BUFF,#08H
LCD_COMM3:
	clr	c
	rlc	a
	clr	LCD_SCLK
	mov	LCD_SID,C
	setb	LCD_SCLK
	djnz	LCD_BIT_CNT_BUFF,LCD_COMM3

	clr	LCD_CS

	pop	psw
	pop	acc
ret
;===============================================
/*
Function:Write data to lcd
*/
lcd_write_data:
	push	acc
	push	psw

	lcall	delay_lcd_wait	        ;INSTEAD OF CHECKING BF STATE
	setb	LCD_CS   		;Enable lcd
	
	;Write the 1th byte
	mov		LCD_BIT_CNT_BUFF,#08H
	mov		a,#11111010B  		;'11111'+RW+RS+'0'
LCD_DATA1:	
	clr		c
	rlc		a
	clr		LCD_SCLK
	mov		LCD_SID,C
	setb	LCD_SCLK
	djnz	LCD_BIT_CNT_BUFF,LCD_DATA1

	;Write the 2th byte
	mov		a,LCD_DATA_BUFF
	anl		a,#0F0H
	mov		LCD_BIT_CNT_BUFF,#8
LCD_DATA2:	
	clr		c
	rlc		a
	clr		LCD_SCLK
	mov		LCD_SID,C
	setb	LCD_SCLK
	djnz	LCD_BIT_CNT_BUFF,LCD_DATA2

	;Write the 3th byte
	mov		a,LCD_DATA_BUFF
	swap	a
	anl		a,#0F0H
	mov		LCD_BIT_CNT_BUFF,#8
LCD_DATA3:	
	clr		c	
	rlc		a
	clr		LCD_SCLK
	mov		LCD_SID,C
	setb	LCD_SCLK
	djnz	LCD_BIT_CNT_BUFF,LCD_DATA3

	clr		LCD_CS

	pop		psw
	pop		acc
ret

;===============================================
/*
LCD_STRING_LENGTH:The length of string 
DPTR: The table of string
*/
display_string:
	push	acc

DISP_STRING_LP:		
	clr		a
	movc	a,@A+DPTR
	mov		LCD_DATA_BUFF,a
	lcall	lcd_write_data
	inc		DPTR
	djnz	LCD_STRING_LENGTH,DISP_STRING_LP

	pop		acc
	ret
;===============================================
;===============================================
DELAY1:
	MOV  R7,#010H
D11:	
	MOV  R6,#010H
	DJNZ R6,$
	DJNZ R7,D11
	RET
;===============================================
DELAY:
	MOV  R1,#00H
D2:	MOV  R2,#00H
	DJNZ R2,$
	DJNZ R1,D2
	RET
;===============================================
delay_lcd_wait:
	MOV  VAR_DELAY_1,#010H
D111:	
	MOV  VAR_DELAY_2,#010H
	DJNZ VAR_DELAY_2,$
	DJNZ VAR_DELAY_1,D111
	ret
;*****************************************************************
;Delay for (50+2) us
delay_50:
	mov	VAR_DELAY,#25
	djnz	VAR_DELAY,$
	ret
;*****************************************************************
;Delay for (8+2) us
delay_8:
	mov	VAR_DELAY,#4
	djnz	VAR_DELAY,$
	ret
;*****************************************************************
;Delay for 500MS
delay_500MS:
	mov	VAR_DELAY_3,#2
DELAY_LOOP_3:
	mov	VAR_DELAY_2,#250
DELAY_LOOP_2:
	mov	VAR_DELAY_1,#250
DELAY_LOOP_1:
	nop
	nop
	djnz	VAR_DELAY_1,DELAY_LOOP_1
	djnz	VAR_DELAY_2,DELAY_LOOP_2	
	djnz	VAR_DELAY_3,DELAY_LOOP_3	
	ret
;*****************************************************************
TAB_STR_TIME: 	DB 54H,49H,4DH,45H,3AH
;*****************************************************************
END
