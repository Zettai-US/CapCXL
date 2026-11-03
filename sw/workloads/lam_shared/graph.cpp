#include "arena.h"
#include <chrono>
#include <vector>
#include <queue>
#include <set>
#include <cassert>
#include <cmath>
#include <iostream>
#include <numeric>
#include <algorithm>
#include <random>
#include <x86intrin.h>
#include "pgas_graph.h"
#include "pgas_algorithms.h"
#include <pgas/pgas_capability.h>
extern "C" void bs_pgas_rebase(pgas_context_t*);
extern "C" size_t capcxl_shared_record_bytes(void);
using Clock=std::chrono::steady_clock;
static void require(bool b){if(!b){std::cerr<<"VALIDATION_FAILED\n";std::abort();}}
static uint64_t fold(const std::vector<int64_t>&a){uint64_t h=1;for(auto x:a)h=(h^uint64_t(x))*1099511628211ULL;return h;}
int main(int argc,char**argv){
 const char *mode_env=getenv("CAPCXL_GRAPH_MODE");std::string mode=mode_env ? mode_env:"baseline";
 int read_mode=mode=="baseline" ? 0:mode=="snapshot" ? 1:mode=="index-cache" ? 2:-1;
 require(read_mode>=0);
 const char *negative=getenv("CAPCXL_GRAPH_NEGATIVE");
 if(negative)require(getenv("CAPCXL_BENCH_BACKEND") && !strcmp(getenv("CAPCXL_BENCH_BACKEND"),"dram"));
 require(argc==4); int n=std::stoi(argv[2]), degree=8, reps=1;std::string alg=argv[3]; omp_set_num_threads(1); bs_open(n*256UL+65536);
 if(alg=="cc" || alg=="sssp")omp_set_num_threads(1);
 require(n>=8 && n<=1048576 && degree>=2 && degree<=32 && reps>=1 && reps<=31);
 pgas_context_t ctx;require(!pgas_init(&ctx,argv[1]));
 // Verify full footprint, overflow, permission and revoked-handle denials.
 suite_cap_mode(1);auto p=pgas_alloc(&ctx,64,PGAS_AFFINITY_LOCAL);uint64_t value=73,copy=0;
 require(!pgas_put(&ctx,p,&value,8));require(!pgas_get(&ctx,&copy,p,8)&&copy==value);
 auto bad=pgas_ptr_add(p,60);require(pgas_put(&ctx,bad,&value,8)==-1);
 bad.offset=UINT64_MAX-1;require(pgas_get(&ctx,&copy,bad,8)==-1);
 suite_cap_restrict(p.flags,1);require(pgas_put(&ctx,p,&value,8)==-1);pgas_free(&ctx,p);
 require(pgas_get(&ctx,&copy,p,8)==-1);
 std::vector<std::vector<int64_t>> adj(n);
 std::mt19937_64 rng(9917);
 for(int u=0;u<n;u++){
  adj[u].push_back((u+1)%n);adj[(u+1)%n].push_back(u);
  for(int j=1;j<degree;j++){int v=rng()%n;if(v!=u){adj[u].push_back(v);adj[v].push_back(u);}}
 }
 std::vector<std::pair<NodeID,NodeID>> edges;
 for(int u=0;u<n;u++){auto&a=adj[u];std::sort(a.begin(),a.end());a.erase(std::unique(a.begin(),a.end()),a.end());for(auto v:a)if(u<v)edges.emplace_back(u,v);}
 PGASGraph<NodeID> graph;graph.Init(&ctx);graph.BuildFromEdgeList(edges,n,false);
 std::vector<int64_t> dist(n,-1);dist[0]=0;std::queue<int> q;q.push(0);
 while(!q.empty()){int u=q.front();q.pop();for(auto v:adj[u])if(dist[v]<0){dist[v]=dist[u]+1;q.push(v);}}
 int64_t triangles=0;
 if(alg=="tc")for(int u=0;u<n;u++)for(auto v:adj[u])if(v>u){auto a=std::upper_bound(adj[u].begin(),adj[u].end(),v);auto b=std::upper_bound(adj[v].begin(),adj[v].end(),v);while(a!=adj[u].end()&&b!=adj[v].end()){if(*a==*b){triangles++;++a;++b;}else if(*a<*b)++a;else ++b;}}
 std::vector<float> scores(n,1.0f/n),temp(n),contrib(n);
 if(alg=="pr")for(int iter=0;iter<20;iter++){for(int u=0;u<n;u++)contrib[u]=scores[u]/adj[u].size();for(int u=0;u<n;u++){float sum=0;for(auto v:adj[u])sum+=contrib[v];temp[u]=(1.0f-0.85f)/n+0.85f*sum;}scores.swap(temp);}
 // The first preflight allocation precedes exactly two CSR allocations in
 // this pinned fixture. Exercise warmed cache invalidation only in DRAM.
 if(negative) {
  graph.BeginReadPhase(read_mode);
  require(graph.OutDegree(0)==(int64_t)adj[0].size());
  fprintf(stderr,"GAPBS_NEGATIVE_ARMED %s\n",negative);fflush(stderr);
  if(!strcmp(negative,"revoke-index")) {suite_cap_revoke(p.flags+1);(void)graph.OutDegree(0);}
  else if(!strcmp(negative,"deny-neighbors")) {suite_cap_restrict(p.flags+2,0);(void)graph.OutNeighbors(0);}
  else if(!strcmp(negative,"revoke-neighbors")) {suite_cap_revoke(p.flags+2);(void)graph.OutNeighbors(0);}
  else require(false);
  fprintf(stderr,"GAPBS_NEGATIVE_MISSED\n");return 77;
 }
 // Reference generation and correctness checks are excluded from timing.
 bs_fork(1);bs_pgas_rebase(&ctx);
 {
  // Preflight denials above always run with checks on. Only the measured
  // permission-check arm follows the explicit experiment mode.
  const char *checks=getenv("CAPCXL_APP_CHECK");
  require(checks && (!strcmp(checks,"0") || !strcmp(checks,"1")));
  suite_cap_mode(checks[0]=='1');graph.FlushGraph();bs_barrier();
  uint64_t checks_before=suite_cap_calls();
  uint64_t checksum=0;double seconds=0;uint64_t start_ns=bs_now(),end_ns=0;auto start=Clock::now();
  graph.BeginReadPhase(read_mode);uint64_t prepared_ns=bs_now();
  if(alg=="bfs") {auto r=PGASBFS(graph).Run(0);end_ns=bs_now();seconds=r.time_seconds;require(r.depth==dist);for(int v=1;v<n;v++)require(r.parent[v]>=0&&dist[r.parent[v]]==dist[v]-1&&std::binary_search(adj[v].begin(),adj[v].end(),r.parent[v]));checksum=fold(r.depth);}
  else if(alg=="sssp"){auto r=PGASSSSP(graph).Run(0);end_ns=bs_now();seconds=r.time_seconds;require(r.dist==dist);checksum=fold(r.dist);}
  else if(alg=="cc"){auto r=PGASCC(graph).Run();end_ns=bs_now();seconds=r.time_seconds;require(r.num_components==1);require(std::all_of(r.comp.begin(),r.comp.end(),[&](auto x){return x==r.comp[0];}));checksum=r.num_components;}
  else if(alg=="pr"){auto r=PGASPageRank(graph,0.85f,0,20).Run();end_ns=bs_now();seconds=r.time_seconds;double err=0;for(int u=0;u<n;u++)err+=std::abs(r.scores[u]-scores[u]);require(err<1e-5);checksum=0;for(auto v:r.scores)checksum+=uint64_t(v*1e12);}
  else if(alg=="tc"){auto r=PGASTriangleCounting(graph).Run();end_ns=bs_now();seconds=std::chrono::duration<double>(Clock::now()-start).count();require(r==triangles);checksum=r;}
  else abort();
  printf("GAPBS_OPT_RESULT {\"role\":%d,\"mode\":\"%s\",\"allocator_record_bytes\":%zu,\"index_cache_bytes\":%zu,\"index_prepare_ns\":%lu,\"permission_checks\":%lu}\n",
         bs_role(),mode.c_str(),capcxl_shared_record_bytes(),graph.IndexCacheBytes(),prepared_ns-start_ns,suite_cap_calls()-checks_before);fflush(stdout);
  graph.EndReadPhase();
  (void)seconds;bs_record_span(1,start_ns,end_ns,checksum);
  std::string config="{\"algorithm\":\""+alg+"\",\"nodes\":"+std::to_string(n)+",\"edges\":"+std::to_string(edges.size())+",\"threads_per_process\":1}";
  bs_finish("gapbs",config.c_str());
 }
 pgas_finalize(&ctx);
}
