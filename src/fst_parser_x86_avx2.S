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

;  note of function 


; data section
SECTION .data
	; This are the mask to extract numbers 
	balign 64

	; mask of '|' 
	my_mask_seperator db 0x01 

	; mask of '=' 
	my_mask_equal_ db 0x3D 

	;                  34          	 38 
	my_mask_fatnum_ db 0x33 , 0x34 , 0x33 ,  0x38 

	;                  49          	 56            55 
	my_mask_string_ db 0x34 , 0x39 , 0x35 , 0x36 , 0x35 , 0x35 

	;                   35            54            40
	my_mask_singles_ db 0x33 , 0x35 , 0x35 , 0x34 , 0x34 , 0x30

	;                 44        
	my_mask_price_ db 0x34 , 0x34
	
; Uninintiliazed data area 
SECTION .bss

; code segment 
SECTION .text
extern my_firm_name
; int parse_impl_singleline(void* payload_addr , void* parsed_addr , unsigedn char* my_target_id  , size_t sz );
; NOTE : on global_parse_impL_singleline  ; cannot be less than a cache lien DONE for uptimal loads and reads

; parseimpl(void* py_addr , void* parsed_addr , size_t sz ){
; There should be startegy for single line 
; There should be for multiple reads 

; NOTE : singel line is useful 
	; int count = 0 ; 
	; int amoutn = 0 
	; while(sz >= count ){
	; for now alwasy assume sttuff is aligned topgether 
		; if(py_addr[count] != '8' ){ /* could use a cmp with fix and 8 
			; find_start_point();
		;}
		; count = count + 13
		; size sz_inner = convertTointegrer(py_addr[coutn]); 
		; int k = 0 ; 
		; while(k < sz_inner){ // this can be converted into a straight loop that evrthing is found at once 
			;find next | and then use that as incrementing to saving
			;if unknown value just skip parsing it 
			; until loop is finshed 
		; }
	; }
;}

; input_buf -> rdi , output_buf -> rsi  ,  sz -> rdx 
; This implementation will be used int hte multi line file


; struct 
;struct alignas(64) parsed_data{                                                                                                
 ;         std::uint64_t m_price ;                                                                                                
 ;         std::uint64_t m_sendercomp_id ;                                                                                        
 ;       std::uint64_t m_targetcomp_id ;                                                                                        
 ;         std::uint64_t m_symbol ;                                                                                               
 ;         std::uint32_t m_msg_sequence ;                                                                                         
 ;         std::uint32_t m_order_qty ;                                                                                            
 ;         std::uint8_t m_side;                                                                                                   
 ;         std::uint8_t m_order_type;                                                                                             
 ;         std::uint8_t m_msg_type ;                                                                                              
 ;         std::uint8_t m_parse_status ;                                                                                          
 ; };

; ========================= formula for cnovertin to whole numebrs ;
/* keep 

	add rcx , 1 ; add 1 to the shift 

	sub r10 , 0x3030303030303030 ; mask to bring out only characters

	shl r9 , cl ; shift after the 1st 0x01 mask 

	lzcnt rcx , r9 ; shift after 2nd 0x01 mask
	
	 ; shr r10 , cl ; seperate the the size alone as stand alone single digit ascii 

	;=================== changing to count length ================== ; delete this later
; EVEN 
	mov r13 , r10 ; take a copy of r10 the digits i.e [ 1 , 2 , 3, 4, 0 , 0 ,0 ,0 ] 
	mov r12 , 0x00FF00FF00FF00FF ; mask for even bytes 
	and r13 , r12 ; mask to onyl get even positions 

; ODD 
	shr r10 ,  8 ; mOve postions to even address 
	and r10 , r12 ; mask for only the even position  
 ; Multiply the tens by 10
	lea r13 , [r13 + (r13 * 4)] 
	lea r13 , [r10 + (r13*2)]

	; Multiply now by 100
	mov r10 , r13 
	mov r12 , 0x0000FFFF0000FFFF
	and r13 , r12 

 1 file changed, 10 insertions(+), 1 deletion(-)
Enumerating objects: 7, done.
Counting objects: 100% (7/7), done.
Delta compression using up to 6 threads
; oDD 
	shr r10 , 16 
	and r10 , r12 
	; mutiply by 100 
	imul  r13 , r13 , 100
	add r10 , r13 
	bswap r10 , r10 ; correct the positioning of the value in order to us e it  

	; r10 contians size 
	;==== align to a 64 bytes 
	cmp r10 , 490
	jg cold_path_large

	; Loop program to finihs in one to two loop iteration for single scalar 
	; switch statement to jump to corrrect loop stage 
	; friction point 

	*/

; Function to parse single line max is 256 bytes 
; int parse_impl_singleline(void* __restrict__ payload_addr , void* __restrict__ parsed_addr , size_t sz )
; payload_addr -> rdi , parserd _addr -> rsi , sz -> rdx 
; This is a hot pathn should be placed together in the 4kb hot libary 
parse_single_line : 
	mov rbp , rsp 
	sub rsp , 16 
	cmp edx , 64 
	je one_line 
	cmp edx , 128 
	je two_line 
	cmp edx , 192
	je three_line 
	cmp edx , 256
	je four_line 
	
one_line:
	vmovdqa ymm0 , [rdi] ; pull first 32 bytes of cacheline  
	vmovdqa ymm1 , [rdi + 32 ] ; pull second batch of cacheline

	; mask out for = 	
	vpbroadcastb ymm2 , [my_mask_equal_] ; broad cast mask of =  
	vpbroadcastb ymm3 , [my_mask_seperator] ; broad cast mask of |
	
	vpcmpeqb ymm6  , ymm2 , ymm0  ; mask out = 
	vpcmpeqb ymm7 , ymm2 , ymm1 ; mask out = 
	vpcmpeqb ymm8 , ymm3 , ymm0  ; mask out seperator 
	vpcmpeqb ymm9 , ymm3 , ymm1 ; mask out seperator 

	; Finding price 
	vpbroadcastb ymm4 , [my_mask_price_] ; broad cast mask of 0x34
	vpcmpeqb  ymm5 , ymm4 , ymm0 ; mask out 0x34 
	vpmovdqa ymm10 , ymm5 
	vpcmpeqb  ymm4 , ymm4 , ymm1 ; mask of 0x34
	vpmovdqa ymm10 , ymm4 

	

	vpmovmskb rax  
	



	

		
two_line: 
three_line : 
four_line:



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
