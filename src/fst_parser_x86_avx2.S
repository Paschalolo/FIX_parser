;
; Author : Paschal Ahanmisi 
; Date : October 2026 
 
; Copyright (c) 2026 <pastechnology1@gmail.com>

; Permission is hereby granted, free of charge, to any person obtaining a copy
; of this software and associated documentation files (the "Software"), to deal
; in the Software without restriction, including without limitation the rights
; to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
; copies of the Software, and to permit persons to whom the Software is
; furnished to do so, subject to the following conditions:

%include "hash_params.inc"

; data section
SECTION .data
	; Offset functions
	align 64
	line_jump_table
		dq cold_packet 
		dq one_line ; 64 bytes 
		dq two_line  ; 128 bytes 
		dq three_line ; 156 bytes 
		dq four_lines ; 256 bytes 
	; This are the mask to extract numbers 

	; mask of '|' 
	my_mask_seperator:  db 0x7C 

	; mask of '=' 
	my_mask_equal_ : db 0x3D 
	
	;                   35            54            40
	my_mask_singles_ : db 0x33 , 0x35 , 0x35 , 0x34 , 0x34 , 0x30

	;                  34          	 38 
	my_mask_fatnum_:  db 0x33 , 0x34 , 0x33 ,  0x38 

	;                  49          	 56            55 
	my_mask_string_ : db 0x34 , 0x39 , 0x35 , 0x36 , 0x35 , 0x35 


	;                 44        
	my_mask_price_: db 0x34 , 0x34

	balign 8 
	my_point_dot_ : dq 0x2E2E2E2E2E2E2E2E   
	my_point_seperator_ : dq 0x7C7C7C7C7C7C7C7C   
	my_mask1_seperator :  dq  0xFF00000000000000
	ascii_zero_8:   dq 0x3030303030303030
	mask_low_bytes: dq 0x00FF00FF00FF00FF
	mask_low_words: dq 0x0000FFFF0000FFFF
; Uninintiliazed data area 
SECTION .bss

; code segment 
SECTION .text
extern my_firm_name
extern MAGIC_HASH_SYMBOL
extern MAGIC_SHIFT

;Macros 

%macro HASH_FUNCTION 2 
	; Hashing function 
	; uint32_t idx = ((key ^ (key >> shift)) * HASH_MAGIC) >> 58;
	mov %2 , %1 
	shl %1 , MAGIC_SHIFT
	xor %1 , %2 
	imul %1 , qword[MAGIC_HASH_SYMBOL] ; write magic hash to dq 
	shr %1 , SHIFT_BIT_MAGIC ; write to shift bit magic  
%endmacro 

; Function to parse single line max is 256 bytes 
; int parse_impl_singleline(void* __restrict__ payload_addr , void* __restrict__ parsed_addr , size_t sz )
; payload_addr -> rdi , parserd _addr -> rsi , sz -> rdx 
; This is a hot pathn should be placed together in the 4kb hot libary
parse_single_line : 
	mov rbp , rsp 
	sub rsp , 16 
	 ; shr edx , 6
	;cmp edx , 4 
	; cmovg rdx , 0
	; lea rax , [rel line_jump_table ]
	; jmp qword [rax * rdx]

	; svaing grace vpmaskmovd or vpmaskmovq for conditional moves 
	; HAVE  A SCRATCH BYTE LOCATIO WHERE ALL ZERO MASKS ARE WRITTEN TO HAVE 8 BYTES A LEAST FOR JUNK DATA 
; NOTE  TWO PHASE OF THE PASER 
; * parsing and placing offset in registers
; * extraction of valkues and copying to memory 
; Two registers used to hold offset of up to 255 
; rax , r9 
; Numbers offset held in registers 
; rax || 34 || 38 || 55 || 56 || 49 || 40 || 54 || 35 || 
; r9 ; || ........... || 44 ||
; To exploit the execution ports use of the functional units will be overlapped to squeeze the most perfomrance out of it


	xor rax , rax ; clear the registers needed 
	xor r9 , r9 
	vmovdqa ymm0 , [rdi] ; pull first 32 bytes of cacheline  
	vmovdqa ymm1 , [rdi + 32 ] ; pull second batch of cacheline

	; mask out for = 	
	vpbroadcastb ymm2 , byte [my_mask_equal_] ; broad cast mask of =  
	vpbroadcastb ymm3 , byte [my_mask_seperator] ; broad cast mask of |
	
	vpcmpeqb ymm6  , ymm2 , ymm0  ; mask out = 
	vpcmpeqb ymm7 , ymm2 , ymm1 ; mask out =

	vpcmpeqb ymm8 , ymm3 , ymm0  ; mask out |  
	vpcmpeqb ymm9 , ymm3 , ymm1 ; mask out |
	
	; Checks for bleeding edge case 
	vpalignr  ymm10 , ymm6 , ymm7  , 4  ; extract the bits 
	vpalignr  ymm11 , ymm8 , ymm9 , 4  ; extract the bits 
	vpcmpeqb ymm12 , ymm12 , ymm12 ; extract a mask 
	vpsrldq ymm12 , ymm12 , 24
	; make sure to shift ymm11 and ymm12 to proper position 
	vpand ymm10 , ymm10 , ymm12 
	vpand ymm11 , ymm11 ,  ymm12
	vpand ymm10 , ymm10 , ymm11 

	; reduction  
	vpsrldq ymm6 , ymm6 , 1
	vpsrldq ymm7 , ymm7 , 1

	vpsrldq ymm8 , ymm8 , 4 
	vpsrldq ymm9 , ymm9 , 4

	vpand ymm6 , ymm6 , ymm8 	
	vpand ymm8 , ymm8 , ymm9

	; 35 offset 
	vpbroadcastb ymm4 , byte[my_mask_singles_ ] ; mask for 0x33  
	vpbroadcastb ymm5 , byte[my_mask_singles_ + 1] ; mask for 0x35 
	
	vpcmpeqb ymm4 , ymm4 , ymm0 
	vpcmpeqb ymm5 , ymm5 , ymm0

	vpsrldq ymm4 , ymm4 ,3 
	vpsrldq ymm5 , ymm5 , 2

	vpand ymm3 , ymm4 , ymm5
	
	vpand ymm2 , ymm6 , ymm3
	vpmovmskb r8 , ymm2 ; move mask to r8
	
	; count number of zeros 
	lzcnt r8w , r8w
	mov al , r8b ; move count to last position in byte

	; extarcting 54  

	vpbroadcastb ymm4 , byte[my_mask_singles_+ 1] ; mask for 0x35  
	vpbroadcastb ymm5 , byte[my_mask_singles_ + 3] ; mask for 0x34
	
	vpcmpeqb ymm7 , ymm4 , ymm0 ; mask with 0x35 
	vpcmpeqb ymm9 , ymm5 , ymm0 ; mask with  0x34
	
	vpcmpeqb ymm2 , ymm4 , ymm1  ; mask seocnd line with 0x35 
	vpcmpeqb ymm3 , ymm5 , ymm1 ; mask second line with 0x34 
	
	; for edge cases save values in case 
	vpalignr ymm13 , ymm7 , ymm2 , 4 ; check in manuals later high level moving bug 
	vpalignr ymm14 , ymm9 , ymm3 , 4
	;-----------------------

	vpsrldq ymm7 , ymm7 ,3  ; shift results into place 
	vpsrldq ymm9 , ymm9 , 2

	vpsrldq ymm2 , ymm2 , 3
	vpsrldq ymm3 , ymm3 , 2

	vpand ymm7 , ymm7 , ymm9 ; combine masks
	vpand ymm2 , ymm2, ymm3; combine masks

	vpand ymm7 , ymm7 , ymm6 ; mask with mask of (| and =)
	vpand ymm2 , ymm8 , ymm2 ; mask with mask of (| and =)

	vpmovmskb r8 , ymm7 ; move mask to r8
	vpmovmskb r10 , ymm2 ; move other mask to r10
	shl r8 , 32 ; move r8 << 32 
	or r8 , r10 ; mix both values 

	; count number of zeros 
	lzcnt r8 , r8
	cmp r8 , 64
	cmove r8 , 0 ; if no bits found move r8 to zero hence value is set to zero  
	shl r8 , 8
	or rax , r8 ; move to bits 15 : 8 

	; explore edge case for 54 This is in case of a bleed  
	vpand ymm13 , ymm12 , ymm13 ; mask to explcit only select my 8byte window  
	vpand ymm14 , ymm12 , ymm14  ; mask to select my 8byte window
	
	; shifting to the right position 
	vpsrldq ymm13 , ymm13, 3
	vpsrldq ymm14, ymm14 , 2

	; and with saved compute 
	vpand ymm13 , ymm14 , ymm13 
	vpand ymm13 , ymm10 , ymm13

	; extract edge case values 
	vpmovmskb r8 , ymm13 ; move mask to r8
	; caclulate mask count this is based on moving by 4 bytes 
	
	lzcnt r8 , r8
	add r8 , 4 
	cmp r8 , 68
	cmove r8 , 0
	shl r8 , 8 ; shift r8 << 8 bits
	or rax , r8

	; PLace blocks here to kill dependencies pxor and show it can reuse registers */

	; extarcting 40  

	vpbroadcastb ymm4 , byte[my_mask_singles_+ 4] ; mask for 0x34 
	vpbroadcastb ymm5 , byte[my_mask_singles_ + 5] ; mask for 0x30
	
	vpcmpeqb ymm7 , ymm4 , ymm0 ; mask with 0x34 
	vpcmpeqb ymm9 , ymm5 , ymm0 ; mask with  0x30
	
	vpcmpeqb ymm2 , ymm4 , ymm1  ; mask seocnd line with 0x34 
	vpcmpeqb ymm3 , ymm5 , ymm1 ; mask second line with 0x30
	
	; for edge cases save values in case 
	vpalignr ymm13 , ymm7 , ymm2 , 4 ; check in manuals later high level moving bug 
	vpalignr ymm14 , ymm9 , ymm3 , 4
	;-----------------------

	vpsrldq ymm7 , ymm7 ,3  ; shift results into place 
	vpsrldq ymm9 , ymm9 , 2

	vpsrldq ymm2 , ymm2 , 3
	vpsrldq ymm3 , ymm3 , 2

	vpand ymm7 , ymm7 , ymm9 ; combine masks
	vpand ymm2 , ymm2, ymm3; combine masks

	vpand ymm7 , ymm7 , ymm6 ; mask with mask of (| and =)
	vpand ymm2 , ymm8 , ymm2 ; mask with mask of (| and =)

	vpmovmskb r8 , ymm7 ; move mask to r8
	vpmovmskb r10 , ymm2 ; move other mask to r10
	shl r8 , 32 ; move r8 << 32 
	or r8 , r10 ; mix both values 

	; count number of zeros 
	lzcnt r8 , r8
	cmp r8 , 64
	cmove r8 , 0 ; if no bits found move r8 to zero hence value is set to zero  
	shl r8 ,16 
	or rax , r8 ; move to bits 23 : 16 

	; explore edge case for 54 This is in case of a bleed  
	vpand ymm13 , ymm12 , ymm13 ; mask to explcit only select my 8byte window  
	vpand ymm14 , ymm12 , ymm14  ; mask to select my 8byte window
	
	; shifting to the right position 
	vpsrldq ymm13 , ymm13, 3
	vpsrldq ymm14, ymm14 , 2

	; and with saved compute 
	vpand ymm13 , ymm14 , ymm13 
	vpand ymm13 , ymm10 , ymm13

	; extract edge case values 
	vpmovmskb r8 , ymm13 ; move mask to r8
	; caclulate mask count this is based on moving by 4 bytes 
	
	lzcnt r8 , r8
	add r8 , 4 
	cmp r8 , 68
	cmove r8 , 0
	shl r8 , 16 ; shift r8 << 16 bits

	
; pxor remove dependeicies 


	; extarcting 49  

	vpbroadcastb ymm4 , byte[my_mask_string_] ; mask for 0x34 
	vpbroadcastb ymm5 , byte[my_mask_string_ + 1 ] ; mask for 0x39
	
	vpcmpeqb ymm7 , ymm4 , ymm0 ; mask with 0x34 
	vpcmpeqb ymm9 , ymm5 , ymm0 ; mask with  0x39
	
	vpcmpeqb ymm2 , ymm4 , ymm1  ; mask seocnd line with 0x34 
	vpcmpeqb ymm3 , ymm5 , ymm1 ; mask second line with 0x39
	
	; for edge cases save values in case 
	vpalignr ymm13 , ymm7 , ymm2 , 4 ; check in manuals later high level moving bug 
	vpalignr ymm14 , ymm9 , ymm3 , 4
	;-----------------------

	vpsrldq ymm7 , ymm7 ,3  ; shift results into place 
	vpsrldq ymm9 , ymm9 , 2

	vpsrldq ymm2 , ymm2 , 3
	vpsrldq ymm3 , ymm3 , 2

	vpand ymm7 , ymm7 , ymm9 ; combine masks
	vpand ymm2 , ymm2, ymm3; combine masks

	vpand ymm7 , ymm7 , ymm6 ; mask with mask of (| and =)
	vpand ymm2 , ymm8 , ymm2 ; mask with mask of (| and =)

	vpmovmskb r8 , ymm7 ; move mask to r8
	vpmovmskb r10 , ymm2 ; move other mask to r10
	shl r8 , 32 ; move r8 << 32 
	or r8 , r10 ; mix both values 

	; count number of zeros 
	lzcnt r8 , r8
	cmp r8 , 64
	cmove r8 , 0 ; if no bits found move r8 to zero hence value is set to zero  
	shl r8 , 24  
	or rax , r8 ; move to bits  31 : 24 

	; explore edge case for 54 This is in case of a bleed  
	vpand ymm13 , ymm12 , ymm13 ; mask to explcit only select my 8byte window  
	vpand ymm14 , ymm12 , ymm14  ; mask to select my 8byte window
	
	; shifting to the right position 
	vpsrldq ymm13 , ymm13, 3
	vpsrldq ymm14, ymm14 , 2

	; and with saved compute 
	vpand ymm13 , ymm14 , ymm13 
	vpand ymm13 , ymm10 , ymm13

	; extract edge case values 
	vpmovmskb r8 , ymm13 ; move mask to r8
	; caclulate mask count this is based on moving by 4 bytes 
	
	lzcnt r8 , r8
	add r8 , 4 
	cmp r8 , 68
	cmove r8 , 0
	shl r8 , 24 ; shift r8 << 24 bits



	; extarcting 56  

	vpbroadcastb ymm4 , byte[my_mask_string_ + 2 ] ; mask for 0x35 
	vpbroadcastb ymm5 , byte[my_mask_string_ + 3 ] ; mask for 0x36
	
	vpcmpeqb ymm7 , ymm4 , ymm0 ; mask with 0x35
	vpcmpeqb ymm9 , ymm5 , ymm0 ; mask with  0x36
	
	vpcmpeqb ymm2 , ymm4 , ymm1  ; mask seocnd line with 0x35 
	vpcmpeqb ymm3 , ymm5 , ymm1 ; mask second line with 0x36
	
	; for edge cases save values in case 
	vpalignr ymm13 , ymm7 , ymm2 , 4 ; check in manuals later high level moving bug 
	vpalignr ymm14 , ymm9 , ymm3 , 4
	;-----------------------

	vpsrldq ymm7 , ymm7 ,3  ; shift results into place 
	vpsrldq ymm9 , ymm9 , 2

	vpsrldq ymm2 , ymm2 , 3
	vpsrldq ymm3 , ymm3 , 2

	vpand ymm7 , ymm7 , ymm9 ; combine masks
	vpand ymm2 , ymm2, ymm3; combine masks

	vpand ymm7 , ymm7 , ymm6 ; mask with mask of (| and =)
	vpand ymm2 , ymm8 , ymm2 ; mask with mask of (| and =)

	vpmovmskb r8 , ymm7 ; move mask to r8
	vpmovmskb r10 , ymm2 ; move other mask to r10
	shl r8 , 32 ; move r8 << 32 
	or r8 , r10 ; mix both values 

	; count number of zeros 
	lzcnt r8 , r8
	cmp r8 , 64
	cmove r8 , 0 ; if no bits found move r8 to zero hence value is set to zero  
	shl r8 , 32   
	or rax , r8 ; move to bits  39 : 32 

	; explore edge case for 54 This is in case of a bleed  
	vpand ymm13 , ymm12 , ymm13 ; mask to explcit only select my 8byte window  
	vpand ymm14 , ymm12 , ymm14  ; mask to select my 8byte window
	
	; shifting to the right position 
	vpsrldq ymm13 , ymm13, 3
	vpsrldq ymm14, ymm14 , 2

	; and with saved compute 
	vpand ymm13 , ymm14 , ymm13 
	vpand ymm13 , ymm10 , ymm13

	; extract edge case values 
	vpmovmskb r8 , ymm13 ; move mask to r8
	; caclulate mask count this is based on moving by 4 bytes 
	
	lzcnt r8 , r8
	add r8 , 4 
	cmp r8 , 68
	cmove r8 , 0
	shl r8 , 32 ; shift r8 << 32 bits



	; extarcting 55  

	vpbroadcastb ymm4 , byte[my_mask_string_ + 2 ] ; mask for 0x35 
	vpbroadcastb ymm5 , byte[my_mask_string_ + 2 ] ; mask for 0x35
	
	vpcmpeqb ymm7 , ymm4 , ymm0 ; mask with 0x35
	vpcmpeqb ymm9 , ymm5 , ymm0 ; mask with  0x35
	
	vpcmpeqb ymm2 , ymm4 , ymm1  ; mask seocnd line with 0x35 
	vpcmpeqb ymm3 , ymm5 , ymm1 ; mask second line with 0x35
	
	; for edge cases save values in case 
	vpalignr ymm13 , ymm7 , ymm2 , 4 ; check in manuals later high level moving bug 
	vpalignr ymm14 , ymm9 , ymm3 , 4
	;-----------------------

	vpsrldq ymm7 , ymm7 ,3  ; shift results into place 
	vpsrldq ymm9 , ymm9 , 2

	vpsrldq ymm2 , ymm2 , 3
	vpsrldq ymm3 , ymm3 , 2

	vpand ymm7 , ymm7 , ymm9 ; combine masks
	vpand ymm2 , ymm2, ymm3; combine masks

	vpand ymm7 , ymm7 , ymm6 ; mask with mask of (| and =)
	vpand ymm2 , ymm8 , ymm2 ; mask with mask of (| and =)

	vpmovmskb r8 , ymm7 ; move mask to r8
	vpmovmskb r10 , ymm2 ; move other mask to r10
	shl r8 , 32 ; move r8 << 32 
	or r8 , r10 ; mix both values 

	; count number of zeros 
	lzcnt r8 , r8
	cmp r8 , 64
	cmove r8 , 0 ; if no bits found move r8 to zero hence value is set to zero  
	shl r8 , 40   
	or rax , r8 ; mov to 40 bit position  

	; explore edge case for 54 This is in case of a bleed  
	vpand ymm13 , ymm12 , ymm13 ; mask to explcit only select my 8byte window  
	vpand ymm14 , ymm12 , ymm14  ; mask to select my 8byte window
	
	; shifting to the right position 
	vpsrldq ymm13 , ymm13, 3
	vpsrldq ymm14, ymm14 , 2

	; and with saved compute 
	vpand ymm13 , ymm14 , ymm13 
	vpand ymm13 , ymm10 , ymm13

	; extract edge case values 
	vpmovmskb r8 , ymm13 ; move mask to r8
	; caclulate mask count this is based on moving by 4 bytes 
	
	lzcnt r8 , r8
	add r8 , 4 
	cmp r8 , 68
	cmove r8 , 0
	shl r8 , 40 ; shift r8 << 32 bits



	; extarcting  38   

	vpbroadcastb ymm4 , byte[my_mask_fatnum_] ; mask for 0x33 
	vpbroadcastb ymm5 , byte[my_mask_fatnum_  + 3 ] ; mask for 0x38
	
	vpcmpeqb ymm7 , ymm4 , ymm0 ; mask with 0x33
	vpcmpeqb ymm9 , ymm5 , ymm0 ; mask with  0x38
	
	vpcmpeqb ymm2 , ymm4 , ymm1  ; mask seocnd line with 0x33 
	vpcmpeqb ymm3 , ymm5 , ymm1 ; mask second line with 0x38
	
	; for edge cases save values in case 
	vpalignr ymm13 , ymm7 , ymm2 , 4 ; check in manuals later high level moving bug 
	vpalignr ymm14 , ymm9 , ymm3 , 4
	;-----------------------

	vpsrldq ymm7 , ymm7 ,3  ; shift results into place 
	vpsrldq ymm9 , ymm9 , 2

	vpsrldq ymm2 , ymm2 , 3
	vpsrldq ymm3 , ymm3 , 2

	vpand ymm7 , ymm7 , ymm9 ; combine masks
	vpand ymm2 , ymm2, ymm3; combine masks

	vpand ymm7 , ymm7 , ymm6 ; mask with mask of (| and =)
	vpand ymm2 , ymm8 , ymm2 ; mask with mask of (| and =)

	vpmovmskb r8 , ymm7 ; move mask to r8
	vpmovmskb r10 , ymm2 ; move other mask to r10
	shl r8 , 32 ; move r8 << 32 
	or r8 , r10 ; mix both values 

	; count number of zeros 
	lzcnt r8 , r8
	cmp r8 , 64
	cmove r8 , 0 ; if no bits found move r8 to zero hence value is set to zero  
	shl r8 , 48   
	or rax , r8 ; mov to 48 bit position  

	; explore edge case for 54 This is in case of a bleed  
	vpand ymm13 , ymm12 , ymm13 ; mask to explcit only select my 8byte window  
	vpand ymm14 , ymm12 , ymm14  ; mask to select my 8byte window
	
	; shifting to the right position 
	vpsrldq ymm13 , ymm13, 3
	vpsrldq ymm14, ymm14 , 2

	; and with saved compute 
	vpand ymm13 , ymm14 , ymm13 
	vpand ymm13 , ymm10 , ymm13

	; extract edge case values 
	vpmovmskb r8 , ymm13 ; move mask to r8
	; caclulate mask count this is based on moving by 4 bytes 
	
	lzcnt r8 , r8
	add r8 , 4 
	cmp r8 , 68
	cmove r8 , 0
	shl r8 , 48 ; shift r8 << 48 bits


	; extarcting  34  

	vpbroadcastb ymm4 , byte[my_mask_fatnum_  ] ; mask for 0x33 
	vpbroadcastb ymm5 , byte[my_mask_fatnum_  + 1 ] ; mask for 0x34
	
	vpcmpeqb ymm7 , ymm4 , ymm0 ; mask with 0x33
	vpcmpeqb ymm9 , ymm5 , ymm0 ; mask with  0x34
	
	vpcmpeqb ymm2 , ymm4 , ymm1  ; mask seocnd line with 0x33 
	vpcmpeqb ymm3 , ymm5 , ymm1 ; mask second line with 0x34
	
	; for edge cases save values in case 
	vpalignr ymm13 , ymm7 , ymm2 , 4 ; check in manuals later high level moving bug 
	vpalignr ymm14 , ymm9 , ymm3 , 4
	;-----------------------

	vpsrldq ymm7 , ymm7 ,3  ; shift results into place 
	vpsrldq ymm9 , ymm9 , 2

	vpsrldq ymm2 , ymm2 , 3
	vpsrldq ymm3 , ymm3 , 2

	vpand ymm7 , ymm7 , ymm9 ; combine masks
	vpand ymm2 , ymm2, ymm3; combine masks

	vpand ymm7 , ymm7 , ymm6 ; mask with mask of (| and =)
	vpand ymm2 , ymm8 , ymm2 ; mask with mask of (| and =)

	vpmovmskb r8 , ymm7 ; move mask to r8
	vpmovmskb r10 , ymm2 ; move other mask to r10
	shl r8 , 32 ; move r8 << 32 
	or r8 , r10 ; mix both values 

	; count number of zeros 
	lzcnt r8 , r8
	cmp r8 , 64
	cmove r8 , 0 ; if no bits found move r8 to zero hence value is set to zero  
	shl r8 , 64    
	or rax , r8 ; mov to 64 bit position  

	; explore edge case for 54 This is in case of a bleed  
	vpand ymm13 , ymm12 , ymm13 ; mask to explcit only select my 8byte window  
	vpand ymm14 , ymm12 , ymm14  ; mask to select my 8byte window
	
	; shifting to the right position 
	vpsrldq ymm13 , ymm13, 3
	vpsrldq ymm14, ymm14 , 2

	; and with saved compute 
	vpand ymm13 , ymm14 , ymm13 
	vpand ymm13 , ymm10 , ymm13

	; extract edge case values 
	vpmovmskb r8 , ymm13 ; move mask to r8
	; caclulate mask count this is based on moving by 4 bytes 
	
	lzcnt r8 , r8
	add r8 , 4 
	cmp r8 , 68
	cmove r8 , 0
	shl r8 , 64 ; shift r8 << 64 bits


	; extarcting  44  

	vpbroadcastb ymm4 , byte[my_mask_fatnum_ +  + 1 ] ; mask for 0x34 
	vpbroadcastb ymm5 , byte[my_mask_fatnum_  + 1 ] ; mask for 0x34
	
	vpcmpeqb ymm7 , ymm4 , ymm0 ; mask with 0x34
	vmovdqa ymm9 , ymm7 
	
	vpcmpeqb ymm2 , ymm4 , ymm1  ; mask seocnd line with 0x34 
	vpcmpeqb ymm3 , ymm5 , ymm1 ; mask second line with 0x34
	
	; for edge cases save values in case 
	vpalignr ymm13 , ymm7 , ymm2 , 4 ; check in manuals later high level moving bug 
	vpalignr ymm14 , ymm9 , ymm3 , 4
	;-----------------------

	vpsrldq ymm7 , ymm7 ,3  ; shift results into place 
	vpsrldq ymm9 , ymm9 , 2

	vpsrldq ymm2 , ymm2 , 3
	vpsrldq ymm3 , ymm3 , 2

	vpand ymm7 , ymm7 , ymm9 ; combine masks
	vpand ymm2 , ymm2, ymm3; combine masks

	vpand ymm7 , ymm7 , ymm6 ; mask with mask of (| and =)
	vpand ymm2 , ymm8 , ymm2 ; mask with mask of (| and =)

	vpmovmskb r8 , ymm7 ; move mask to r8
	vpmovmskb r10 , ymm2 ; move other mask to r10
	shl r8 , 32 ; move r8 << 32 
	or r8 , r10 ; mix both values 

	; count number of zeros 
	lzcnt r8 , r8
	cmp r8 , 64
	cmove r8 , 0 ; if no bits found move r8 to zero hence value is set to zero  
	mov r9b , r8b , move to low 8 bit

	; explore edge case for 54 This is in case of a bleed  
	vpand ymm13 , ymm12 , ymm13 ; mask to explcit only select my 8byte window  
	vpand ymm14 , ymm12 , ymm14  ; mask to select my 8byte window
	
	; shifting to the right position 
	vpsrldq ymm13 , ymm13, 3
	vpsrldq ymm14, ymm14 , 2

	; and with saved compute 
	vpand ymm13 , ymm14 , ymm13 
	vpand ymm13 , ymm10 , ymm13

	; extract edge case values 
	vpmovmskb r8 , ymm13 ; move mask to r8
	; caclulate mask count this is based on moving by 4 bytes 
	
	lzcnt r8 , r8
	add r8 , 4 
	cmp r8 , 68
	cmove r8 , 0
	mov r9b , r8b

; ==============================================
EXTRACTION BEGINS 
; WE WILL INTERLEAVE IT WITH THE REST LATER 
	; first 32 bytes 
	vpand ymm6 , ymm6 , ymm8 ; ymm6 contians full mask for that  first 32 byte line for | and = 
	; second 32 bytes 
	vpand ymm7 , ymm9 , ymm7 ; ymm7 contains full mask for second 32 byte line  for | and =


	; Finding price 
	vpbroadcastb ymm4 , [my_mask_price_] ; broad cast mask of 0x34

	vpcmpeqb  ymm5 , ymm4 , ymm0 ; mask out 0x34 
	vpmovdqa ymm10 , ymm5
	vpsrldq ymm10 , ymm10 , 3 ; move mask to actual position 
	vpsrldq ymm5 , ymm5 , 2 ; move mask to actual position


	vpcmpeqb  ymm4 , ymm4 , ymm1 ; mask of 0x34
	vpmovdqa ymm11 , ymm4
	vpsrldq ymm11 , ymm11 , 3 ; move mask to the actual position 
	vpsrldq ymm4 , ymm4 , 2 ; move mask to actual position 


	; first 32 bytes
	vpand ymm10  , ymm10 , ymm5
	vpand ymm10 , ymm10 , ymm6
	; second 32 bytes 
	vpand ymm11 , ymm11 , ymm4
	vpand ymm11 , ymm11 , ymm7

	; i.e write to GPR REGISTER
	vpmovmskb eax , ymm10 
	vpmovmskb ecx  , ymm11

; sink issues concerning extraction below na dabove fix ewell 
	shl rax , 32
	or rax , rcx
	mov rbx , 56 ; sink hole  
	lzcnt rax , rax  ; extract position of  mask   
	mov rcx , rax ; temp copy  
	cmp rax , 32 
	cmove rax  ,  rbx 
	mov r8 , [rdi + rax ] ; move the price to r8
	; Extract after decimal 
	vmovq xmm3 , [rdi  + rax ] ; move price for masking 
	vmovq xmm4  , qword [my_point_dot_] ; move mask to r9
	vpcmpeqb xmm3 , xmm3 , xmm4 ; mask out stuff 
	vpmovmskb r9 , xmm3 ; move mask to GPR register  
	; decimal can support up to 6-7 digits 
	mov rax , 8 
	tzcnt r10w , r9w ; find first byte
	sub eax , r10w

; =========================== HEre is where the 65bit swap word is done 


; ================= above value is extracted and written to memory location 
	; SINGLE VALUES 
	;  EXtracting  35 
	vpbroadcastb ymm2 , byte[my_mask_singles_ ] ; contians mask of 0x33
	vpbroadcastb ymm3  , byte[my_mask_singles_  + 1 ] ; contians mask of 0x35 
	vpbroadcastb ymm10  , byte[my_mask_singles_  + 5 ] ; contians mask of 0x30

	; will be used across all the loads 
	vpsubb ymm11 , ymm0 , ymm10 ; values of subtraction 
	vpsubb ymm12 , ymm1 , ymm10 ; values of subtraction 

	; compare bytes 

	vpcmpeqb ymm4 , ymm2 , ymm0
	vpcmpeqb ymm5 , ymm3 , ymm0 

	vpcmpeqb ymm8 , ymm2 , ymm1 
	vpcmpeqb ymm9 , ymm3 , ymm1 
	
	vpsrldq ymm4 , ymm4 , 3 ; shift to position  
	vpsrldq ymm5 , ymm5 , 2 ; shift to position 

	vpsrldq ymm8 , ymm8 , 3 ; shift to position 
	vpsrldq ymm9 , ymm9 , 2 ; shift to posiiton

	vpand ymm4 , ymm4 , ymm5 ; and the position of mask that match 
	vpand ymm8 , ymm8 , ymm9 ; match the position of mask that match

	vpand ymm4 , ymm4 , ymm6 ; mask position with the other mask 
	vpand ymm8 , ymm8 , ymm7 ; maks next 32 byte with other mask 
	

	; Extract bit to lower value 
	vpmovmskb eax , ymm4   
	vpmovmskb ecx , ymm8
	mov ebx , 0
	tzcnt eax , eax 
	cmp eax , 32
	cmove eax , ebx
	tzcnt ecx , ecx 
	cmp ecx , 32 
	cmove rcx , ebx 

	; shift value to the end 
	vpsrldqa ymm4 , ymm11 ,   
		ymm5

	; extracting 54 
	vpbroadcastb  ymm2 , [my_mask_singles_ + 2  ] ; mask for 0x35 
	vpbroadcastb  ymm3 , [my_mask_singles_  + 3 ] ; mask for 0x34
	
	vpsubb ymm11 , ymm0 ,ymm10 ; contians base of first 32 bytes 
	vpsubb ymm12 , ymm1 ,ymm10 ; contains base of second 32 bytes
	
	; compare bytes 
	vpcmpeqb ymm4 , ymm2 , ymm0
	vpcmpeqb ymm5 , ymm3 , ymm0 

	vpcmpeqb ymm8 , ymm2 , ymm1 
	vpcmpeqb ymm9 , ymm3 , ymm1

	vpsrldq ymm4 , ymm4 , 3 ; shift to poisiton 
	vpsrldq ymm5 , ymm5 , 2 ; shift to poisiton

	vpsrldq ymm8 , ymm8 , 3 ; shift to poisiton 
	vpsrldq ymm9 , ymm9 , 2 ; shift to poisiton

	vpand ymm4 , ymm4 , ymm5 ; and the posoiton to mastch 
	vpand ymm8 , ymm8 , ymm9 ; and the posiiton to match 

	vpand ymm4 , ymm4  , ymm6 ; and with the mask of | and =  
	vpand ymm8 , ymm8, ymm7 ; and with the mask of = and |

	; ================== extract the mask and get from position ymmm11 and ymm12

	; coming soon details 

	; extracting 40 
	vpbroadcastb  ymm2 , [my_mask_singles_ + 4  ] ; mask for 0x34 
	vmovdqa ymm3 , ymm10; move mask 0x30 to ymm3 	
	
	vpsubb ymm11 , ymm0 ,ymm10 ; contians base of first 32 bytes 
	vpsubb ymm12 , ymm1 ,ymm10 ; contains base of second 32 bytes
	
	; compare bytes 
	vpcmpeqb ymm4 , ymm2 , ymm0
	vpcmpeqb ymm5 , ymm3 , ymm0 

	vpcmpeqb ymm8 , ymm2 , ymm1 
	vpcmpeqb ymm9 , ymm3 , ymm1

	vpsrldq ymm4 , ymm4 , 3 ; shift to poisiton 
	vpsrldq ymm5 , ymm5 , 2 ; shift to poisiton

	vpsrldq ymm8 , ymm8 , 3 ; shift to poisiton 
	vpsrldq ymm9 , ymm9 , 2 ; shift to poisiton

	vpand ymm4 , ymm4 , ymm5 ; and the posoiton to mastch 
	vpand ymm8 , ymm8 , ymm9 ; and the posiiton to match 

	vpand ymm4 , ymm4  , ymm6 ; and with the mask of | and = 
	vpand ymm8 , ymm8, ymm7 ; and with the mask of = and |
	; ========== extract mask 
	; details coming soon ; 

;================================================

	; EXtract string possitions 
	; extract 49 
	vpbroadcastb  ymm2 , [my_mask_string_  ] ; mask for 0x34 
	vpbroadcastb  ymm3 , [my_mask_string_  + 1  ] ; mask for 0x39 
	
	; compare bytes 
	vpcmpeqb ymm4 , ymm2 , ymm0
	vpcmpeqb ymm5 , ymm3 , ymm0 

	vpcmpeqb ymm8 , ymm2 , ymm1 
	vpcmpeqb ymm9 , ymm3 , ymm1

	vpsrldq ymm4 , ymm4 , 3 ; shift to poisiton 
	vpsrldq ymm5 , ymm5 , 2 ; shift to poisiton

	vpsrldq ymm8 , ymm8 , 3 ; shift to poisiton 
	vpsrldq ymm9 , ymm9 , 2 ; shift to poisiton

	vpand ymm4 , ymm4 , ymm5 ; and the posoiton to mastch 
	vpand ymm8 , ymm8 , ymm9 ; and the posiiton to match 

	vpand ymm4 , ymm4  , ymm6 ; and with the mask of | and = 
	vpand ymm8 , ymm8, ymm7 ; and with the mask of = and |

	; =========== extract the position  to gpr and start chunring string from there 
	; extarct 56

	vpbroadcastb  ymm2 , [my_mask_string_ + 2  ] ; mask for 0x35
	vpbroadcastb  ymm3 , [my_mask_string_  + 3  ] ; mask for 0x36 
	
	; compare bytes 
	vpcmpeqb ymm4 , ymm2 , ymm0
	vpcmpeqb ymm5 , ymm3 , ymm0 

	vpcmpeqb ymm8 , ymm2 , ymm1 
	vpcmpeqb ymm9 , ymm3 , ymm1

	vpsrldq ymm4 , ymm4 , 3 ; shift to poisiton 
	vpsrldq ymm5 , ymm5 , 2 ; shift to poisiton

	vpsrldq ymm8 , ymm8 , 3 ; shift to poisiton 
	vpsrldq ymm9 , ymm9 , 2 ; shift to poisiton

	vpand ymm4 , ymm4 , ymm5 ; and the posoiton to mastch 
	vpand ymm8 , ymm8 , ymm9 ; and the posiiton to match 

	vpand ymm4 , ymm4  , ymm6 ; and with the mask of | and = 
	vpand ymm8 , ymm8, ymm7 ; and with the mask of = and |

	; =========== extract the position  to gpr and start chunring string from there


	; extract 55

	vpbroadcastb  ymm2 , [my_mask_string_  + 4 ] ; mask for 0x35 
	vpbroadcastb  ymm3 , [my_mask_string_  + 4  ] ; mask for 0x35 
	
	; compare bytes 
	vpcmpeqb ymm4 , ymm2 , ymm0
	vpcmpeqb ymm5 , ymm3 , ymm0 

	vpcmpeqb ymm8 , ymm2 , ymm1 
	vpcmpeqb ymm9 , ymm3 , ymm1

	vpsrldq ymm4 , ymm4 , 3 ; shift to poisiton 
	vpsrldq ymm5 , ymm5 , 2 ; shift to poisiton

	vpsrldq ymm8 , ymm8 , 3 ; shift to poisiton 
	vpsrldq ymm9 , ymm9 , 2 ; shift to poisiton

	vpand ymm4 , ymm4 , ymm5 ; and the posoiton to mastch 
	vpand ymm8 , ymm8 , ymm9 ; and the posiiton to match 

	vpand ymm4 , ymm4  , ymm6 ; and with the mask of | and = 
	vpand ymm8 , ymm8, ymm7 ; and with the mask of = and |

	; =========== extract the position  to gpr and start chunring string from there 


; =============================
	; extract fatnums now 
	; ectract 34 

	vpbroadcastb  ymm2 , [my_mask_fatnum_  ] ; mask for 0x33
	vpbroadcastb  ymm3 , [my_mask_fatnum_  + 1  ] ; mask for 0x34 
	
paschalolo@paschalolo-HP-EliteDesk-800-G4-TWR:~/studyWeb/co
	; compare bytes 
	vpcmpeqb ymm4 , ymm2 , ymm0
	vpcmpeqb ymm5 , ymm3 , ymm0 

	vpcmpeqb ymm8 , ymm2 , ymm1 
	vpcmpeqb ymm9 , ymm3 , ymm1

	vpsrldq ymm4 , ymm4 , 3 ; shift to poisiton 
	vpsrldq ymm5 , ymm5 , 2 ; shift to poisiton

	vpsrldq ymm8 , ymm8 , 3 ; shift to poisiton 
	vpsrldq ymm9 , ymm9 , 2 ; shift to poisiton

	vpand ymm4 , ymm4 , ymm5 ; and the posoiton to mastch 
	vpand ymm8 , ymm8 , ymm9 ; and the posiiton to match 

	vpand ymm4 , ymm4  , ymm6 ; and with the mask of | and = 
	vpand ymm8 , ymm8, ymm7 ; and with the mask of = and |

	; =========== extract the position  to gpr and start chunring string from there

	; extarct 38 
	vpbroadcastb  ymm2 , [my_mask_string_  + 2 ] ; mask for 0x33 
	vpbroadcastb  ymm3 , [my_mask_string_  + 3 ] ; mask for 0x38 
	
	; compare bytes 
	vpcmpeqb ymm4 , ymm2 , ymm0
	vpcmpeqb ymm5 , ymm3 , ymm0 

	vpcmpeqb ymm8 , ymm2 , ymm1 
	vpcmpeqb ymm9 , ymm3 , ymm1

	vpsrldq ymm4 , ymm4 , 3 ; shift to poisiton 
	vpsrldq ymm5 , ymm5 , 2 ; shift to poisiton

	vpsrldq ymm8 , ymm8 , 3 ; shift to poisiton 
	vpsrldq ymm9 , ymm9 , 2 ; shift to poisiton

	vpand ymm4 , ymm4 , ymm5 ; and the posoiton to mastch 
	vpand ymm8 , ymm8 , ymm9 ; and the posiiton to match 

	vpand ymm4 , ymm4  , ymm6 ; and with the mask of | and = 
	vpand ymm8 , ymm8, ymm7 ; and with the mask of = and |

	; =========== extract the position  to gpr and start chunring string from there 

	; Extraction points 	
	; Numbers offset held in registers 
	; rax || 34 || 38 || 55 || 56 || 49 || 40 || 54 || 35 || 
	; r9 ; || ........... || 44 ||

	; note masking bug in parser waiting to compare 0x7c


	; Finding 35
	mov ebx , eax 
	and ebx  , 0xFF ; to extract the 35 position
	mov cl , byte[rdi + rbx] ; offset moving the byte to position
	sub cl , 0x30 ; get base number from 0 to Z 
	; note maybe add here for invalid value so dediacte say number 100 for undefined i.e cmov cl , 100
	mov byte[rsi + 38] , cl 

	; finding 54 
	mov ebx , eax 	
	shl ebx , 8 ; shift to the correct position
	and ebx , 0xFF 
	mov cl , byte [rdi + rbx ] ; moving the byte to the position 
	sub cl , 0x30 ; get base number 
	; NOTE MAYBE checks for invalid value and dedicate 100 to undefined 
	mov byte[rsi + 39 ] , cl 

	; finding 40
	mov ebx , eax 
	shl ebx , 16 ; move the 3rd byte to position 
	and ebx , 0xFF
	mov cl , byte[rdi + rbx ] ; move the byte 
	sub cl , 0x30 
	; NOTE MAYBE CHECKS 
	mov byte [rsi + 40] , cl

	; finding 49 
	; i recommendde using hashing its fasters and aviods other problems 
	mov ebx , eax 
	shl ebx , 24
	and ebx , 0xFF
	mov r10 , qword[my_point_seperator_] ; move the mask byte | to check end 
	mov rcx , qword[rdi + rbx ]
	and r10 , rcx ; mask out 0x7C 
	shr r10 , 1 ; bring top bits to 7 bit positon 
	mov r11 , qword[my_mask1_seperator] ; move mask  
	lzcnt r10 , r10 ; count trailing bits 
	sar r11 , r10 ; get the correct mask positon 
	and rcx , r11 ; mask to get bits position
	mov qword[rsi + 8 ] , rcx ; write value back to place 
	
	; finding 56
	; i recommendde using hashing its fasters and aviods other problems 
	mov rbx , rax 
	shl rbx , 32 
	and ebx , 0xFF
	mov r10 , qword[my_point_seperator_] ; move the mask byte | to check end 
	mov rcx , qword[rdi + rbx ] ; bring in the qword 
	and r10 , rcx 
	shr r10 , 1
	mov r11 , qword[my_mask1_seperator] ; move mask  
	lzcnt r10 , r10 ; count trailing bits 
	sar r11 , r10 ; get the correct mask positon 
	and rcx , r11 ; mask to get bits position
	mov qword[rsi + 16 ] , rcx ; write value back to place

	; finding 55
	mov rbx , rax 
	shl rbx , 40
	and ebx , 0xFF 
	mov r10 , qword[my_point_seperator_] ; move the mask byte | to check end
	mov rcx , qword[rdi + rbx] ; bring in the word 
	and r10 , rcx 
	shr r10 , 1 
	mov r11 , qword[my_mask1_seperator] ; move mask  
	lzcnt r10 , r10 ; count trailing bits 
	sar r11 , r10 ; get the correct mask positon // check chnage  
	and rcx , r11 ; mask to get bits position
	
	HASH_FUNCTION rcx , r12 ; computes hash return result in rcx 
	mov word[rsi + 36 ] , cx ; move 16 bit to memory 	

	; finding 38
	xor r12d, r12d 
	mov rbx , rax 
	shl rbx , 48
	and ebx , 0xFF
	mov r10, qword[my_point_seperator_] ; move the mask byte | to check end
	mov rcx , qword[rdi + rbx]; first 8 bytes  
	mov r8b , byte[rdi + rbx  + 8]; last 9 byte 
	and r10 , rcx
	shl r10 , 2 ; check hereb  for comparasion BUG !!! shift 0x7c >> 2  
	tzcnt r10 , r10 ; count trailing bits
	add r10b ,8
	; subtrasct to get actual base value
	xor r11d , r11d 
	cmp r10 , 72 
	cmove r10d , r11d
	cmove r12b , 0xFF
	shrx rcx ,rcx , r10

	cmp r8b , byte [my_mask_seperator]
	cmove r8b , 0
	and r8b , r12b ; r8b contains last 9 byte coudl be zero or a number rcx contains first 8 bytes 
	
	; folding to a 4 byte 
	sub rcx , qword [ ascii_zero_8 ]

	; Round 1 8 BYtes -> 4 * 16bit pairs 
	imul rcx , rcx , 0x0A01 ; odd bytes 
	shr rcx , 8 
	and rcx , qword[mask_low_bytes ]

	; Round 2  4 * 16 bits -> 2 * 32 bits quads 
	imul rcx . rcx , 0x00640001
	shr rcx  , 16
	and rcx , qword[mask_low_words] 
	
	; ROund 3 : 2 32 bits -> 1 32 bits 
	mov r10 , rcx 
	shr rcx , 32 
	imul r10 , r10 , 10000
	add rcx , r10 

	; FOld the 9th byte
	movzx r8d , r8b 
	imul rcx , rcx , 10 
	add ecx ,  r8d
	mov dword[rsi + 32] , rcx

	; finding 34 pad onyl for 8 bytes  
	mov rbx , rax 
	shl rbx , 58
	and ebx , 0xFF
	mov rcx , qword[rdi + rbx ] ; 8 bytes in 
	mov r8 , qword[my_point_seperator_] ; move mask | 
	and r8, rcx ; bug here  calculate first offset maybe using shifting  
	shr r8 , 1
	tzcnt r10 , r10 ; count trailing bits 
	add r10 , 8 
	cmp r10 , 72  
	cmove r10 , 0
	shrx  rcx , rcx , r10
	

	; folding to a 4 byte 
	sub rcx , qword [ ascii_zero_8 ]

	; Round 1 8 BYtes -> 4 * 16bit pairs 
	imul rcx , rcx , 0x0A01 ; odd bytes 
	shr rcx , 8 
	and rcx , qword[mask_low_bytes ]

	; Round 2  4 * 16 bits -> 2 * 32 bits quads 
	imul rcx . rcx , 0x00640001
	shr rcx  , 16
	and rcx , qword[mask_low_words]

	; ROund 3 : 2 32 bits -> 1 32 bits 
	mov r10 , rcx 
	shr rcx , 32 
	imul r10 , r10 , 10000
	add rcx , r10 
	
	mov dword[rsi + 24] , ecx


	; finding 44 
	movzx r9d , r9b 
	lea rax , [rdi + r9] ; compute the adress neccesary 
	mov rcx  , qword [rdi + r9]
	mov r8  , qword[my_point_dot_]
	and r8 , rcx ; fix issue shere 
	shl r8 , 2 
	tzcnt r8 , r8
	shrx  rax , r8 , 3
	lea rax , [rdi + r9 + rax] ; gain the address of the dot
	add rax , 1 ; gain adress after . 
	add r8 , 8
	cmp r8 , 72 
	cmove r8 , 0 
	sub rcx , qword [ ascii_zero_8 ]
	shrx rcx , rcx,  r8

	; for dot 
	mov rax , [rdi + rax ]
	mov r10 , qword[my_point_seperator_]
	; bug here for maskign 
	and r10 , rax 
	shr r10 , 2
	tzcnt r10 , r10
	add r10 , 8 
	cmp r10 , 72
	cmove r10 , 0
	sub rax , qword [ ascii_zero_8 ]
	shrx rax , rax , r10

	; Extracting the numbers using 4byte but shifting 
	; for rcx 

	; Round 1 8 BYtes -> 4 * 16bit pairs 
	imul rcx , rcx , 0x0A01 ; odd bytes 
	shr rcx , 8 
	and rcx , qword[mask_low_bytes ]

	; Round 2  4 * 16 bits -> 2 * 32 bits quads 
	imul rcx . rcx , 0x00640001
	shr rcx  , 16
	and rcx , qword[mask_low_words]

	; ROund 3 : 2 32 bits -> 1 32 bits 
	mov r8 , rcx 
	shr rcx , 32 
	imul r8 , r8 , 10000
	add rcx , r8

	shl rcx , 32 ; mov rcx << 32  

	; for rax 

	; Round 1 8 BYtes -> 4 * 16bit pairs 
	imul rax , rax , 0x0A01 ; odd bytes 
	shr rax , 8 
	and rax , qword[mask_low_bytes ]

	; Round 2  4 * 16 bits -> 2 * 32 bits quads 
	imul rax , rax , 0x00640001
	shr rax  , 16
	and rax , qword[mask_low_words]

	; ROund 3 : 2 32 bits -> 1 32 bits 
	mov r10 , rax 
	shr rax , 32 
	imul r10 , r10 , 10000
	add rax ,r10

	movzx rax , eax
	or rcx , rax  ; rcx | rax 
	mov qword[rsi] , rcx ; store the result 


resync_scan : 
end : 
	add rsp , 16
	mov rsp , rbp
	vzeroupper 
	ret 

cold_path_large : 
	mov rax , -1 
	vzeroupper 
	ret 
section .note.GNU-stack noalloc noexec nowrite progbits
