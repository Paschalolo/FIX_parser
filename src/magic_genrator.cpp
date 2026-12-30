
#include <cstdio>
#include <stock_file.h>

constexpr char m_name_asm[] = "hash_params.inc";
 // constexpr char m_name_cpp[] = "hash_params

/* Make hash function to loop through on the elements counts 
 */
int main(){
	std::FILE* fp = std::fopen(m_name_asm , "w");
	if (fp == nullptr ) {
		std::fprintf(stderr , "fopen failed\n");
	}
	
	std::fclose(fp) ;
	return 0 ; 
}
