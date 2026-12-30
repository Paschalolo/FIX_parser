
#include <cstdio>

constexpr char m_name[] = "hash_params.inc";

int main(){
	std::FILE* fp = std::fopen(m_name , "w");
	if (fp == nullptr ) {
		std::fprintf(stderr , "fopen failed\n");
	}
	
	std::fclose(fp) ;
	return 0 ; 
}
