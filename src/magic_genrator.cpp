
#include <cstdio>
#include <stock_file>
constexpr char m_name[] = "hash_params.inc";


/* Make hash function to loop through on the elements counts 
 */
int main(){
	std::FILE* fp = std::fopen(m_name , "w");
	if (fp == nullptr ) {
		std::fprintf(stderr , "fopen failed\n");
	}
	
	std::fclose(fp) ;
	return 0 ; 
}
