
#include <iterator>
#define  _DEFAULT_SOURCE
#include <sys/mman.h>
#include <linux/mman.h>
#include <fcntl.h>
#include <new> /* FOr hardware destructive inference size*/
#include <cstdio>
#include <cstdlib>
#include <cstdint>
#include <string_view>
#include <array>

extern "C" int parse_impl_singleline(void* __restrict__ payload_addr , void* __restrict__ parsed_addr ,size_t  sz );
extern "C" int parse_impl_multiline(void* __restrict__  payload_addr , void* __restrict__  parsed_addr , size_t sz );

/* My firm name */
extern "C" const char my_firm_name[5] = "PBOI";

enum class Parser_target{
	SINGLELINE , 
	MULTILINE , 
	ALL
};
struct alignas(64) parsed_data{
	std::uint64_t m_price ;
	std::uint64_t m_sendercomp_id ;
	std::uint64_t m_targetcomp_id ;
	std::uint64_t m_symbol ;
	std::uint32_t m_msg_sequence ;
	std::uint32_t m_order_qty ;
	std::uint8_t m_side;
	std::uint8_t m_order_type;
	std::uint8_t m_msg_type ;
	std::uint8_t m_parse_status ;
};


// ======================== UTILITY 
/* Hash collision dectector */ 
uint64_t magic = 0x9E3779B97F4A7C15ULL;
constexpr std::uint64_t pack_symbol(std::string_view str ) noexcept{
	std::uint64_t val {};
	auto sz = str.size() ;
	for(auto i = 0; i < sz   ; i++){
		val |= static_cast<std::uint64_t>(str[i])  << (8ULL * (8 - i))  ;
	}
	return val ;

}

template <size_t SZ>
struct HashTable_builder{
	std::uint64_t magic ;
	std::uint64_t count ;
	std::array<uint64_t, SZ > m_expected{};
};

template <size_t SZ > 
consteval std::uint64_t find_perfect_hash(const std::array<std::string_view , SZ >&  syms){
	std::array<std::uint64_t , SZ> pack_keys {};
	auto sym_sz = syms.size();
	for(size_t i = 0uz ; i < sym_sz; i++ ){pack_keys }
	throw "NO size fonud that fits ";	
}
uint64_t magic = 0x9E3779B97F4A7C15ULL;
// =====================================
template < Parser_target T>
class alignas(64) FIX_Payload_Parser{
	private : 
		void* m_payload_addr_; 
		void* m_parsed_addr_ ;
		unsigned char* m_my_target_id;
		size_t m_parsed_sz_;
	public:
		FIX_Payload_Parser(void* payload_addr ,unsigned char* t_id , size_t sz) noexcept;
		~FIX_Payload_Parser();

		static inline __attribute__((always_inline)) int  parse(void* p_addr , parsed_data *parsed_addr , size_t  sz ){
			return parse_impl_singleline(p_addr , parsed_addr , sz); 
		}
		inline __attribute__((always_inline)) int  parse_multiline(){
			return parse_impl_multiline(m_payload_addr_ , m_parsed_addr_ , m_parsed_sz_);
		}
		void* get_parsed_addr() const {
			return m_parsed_addr_;
		}
	
};


constexpr size_t PARSED_DATA_SZ = sizeof(parsed_data);
constexpr size_t AVG_FIXD_PAYLD_SZ = 128ULL;


// Helper functions 
__attribute__((noinline , cold)) void fail_now(){
	std::fprintf(stderr , "Problem during alllocationa nd initilization\n"); 
	exit(1);
}

// ==============================================================


template <Parser_target T > 
FIX_Payload_Parser<T>::FIX_Payload_Parser(void* payload_addr , unsigned char* t_id , size_t sz ) noexcept{
	if constexpr ((T == Parser_target::ALL) || (T == Parser_target::MULTILINE)){
	if(payload_addr == nullptr || (sz == 0) ){
		fail_now();
	}
	m_payload_addr_ = payload_addr ;
	auto possible_struct_count = (sz / AVG_FIXD_PAYLD_SZ) + (50 * AVG_FIXD_PAYLD_SZ) + 64ULL ;

	auto ptr = mmap(nullptr , possible_struct_count , PROT_READ | PROT_WRITE , MAP_SHARED |MAP_HUGETLB | MAP_HUGE_2MB | MAP_ANONYMOUS , -1 , 0 );
	if(ptr == MAP_FAILED) {
		fail_now();
	}
	int ret = mlock(ptr , possible_struct_count); 
	if(ret == -1 ) {
		fail_now(); 
	}
	ret = madvise(ptr , possible_struct_count , MADV_WILLNEED | MADV_SEQUENTIAL) ; 
	if (ret == - 1){
		fail_now();
	}
	m_parsed_sz_ = possible_struct_count ; 
	m_payload_addr_ = reinterpret_cast<std::uint8_t*>(ptr) + 64ULL ;
	m_my_target_id = t_id;
	volatile int a ;
	// This is to zero out the cache ready for hot loop 
	for(size_t i{0} ; i < possible_struct_count ; i += (2ULL * 1024ULL * 1024ULL)){
		a = *reinterpret_cast<volatile int*>((reinterpret_cast<std::uint8_t*>(m_payload_addr_) + i));		
	}
	}	
}


template <Parser_target T> 
FIX_Payload_Parser<T>::~FIX_Payload_Parser(){
	munmap(m_payload_addr_ , m_parsed_sz_); 
}


int main(){

	return 0;
}
