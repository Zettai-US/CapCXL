#!/usr/bin/env python3
"""Add opt-in read modes to the pinned checked single-node Splash CSR graph.

This fixture freezes the graph and allocation lifetimes during each traversal.
Index-cache fill is timed and private DRAM bytes are reported; every local
index/adjacency access still checks its original PGAS capability and footprint.
It is not a mutable/distributed graph cache or a device-permission cache.
"""
from pathlib import Path

def patch_graph(path):
    path=Path(path);text=path.read_text()
    def replace(old,new):
        nonlocal text
        if text.count(old)!=1:raise ValueError('Pinned graph source changed: '+old[:70])
        text=text.replace(old,new)
    replace('    // Access methods\n', '''    // Frozen-lifetime read phase: 0 baseline, 1 snapshot offsets once,
    // 2 copy only CSR indices into DRAM. Payload adjacency remains in CXL.
    void BeginReadPhase(int mode) {
        if(mode<0 || mode>2 || num_partitions_!=1) abort();
        read_mode_=mode;index_cache_.clear();
        if(mode==2) {
            const auto& part=partitions_[local_node_];
            size_t count=(size_t)LocalCount()+1;
            auto src=(const volatile SGOffset*)pgas_local_checked(
                pgas_ctx_,part.index_ptr,count*sizeof(SGOffset),1);
            index_cache_.resize(count);
            for(size_t i=0;i<count;i++)index_cache_[i]=src[i];
            if(index_cache_[0]!=0 || index_cache_.back()!=part.num_local_edges)abort();
            for(size_t i=1;i<count;i++)if(index_cache_[i]<index_cache_[i-1])abort();
        }
    }
    void EndReadPhase() { read_mode_=0;std::vector<SGOffset>().swap(index_cache_); }
    size_t IndexCacheBytes() const { return index_cache_.capacity()*sizeof(SGOffset); }
    // Access methods
''')
    replace('            return ix[1]-ix[0];', '''            if(read_mode_==2) return index_cache_[local_v+1]-index_cache_[local_v];
            return ix[1]-ix[0];''')
    replace('        auto n=pgas_ptr_add(partitions_[local_node_].neighbors_ptr,ix[0]*sizeof(DestT));', '''        if(read_mode_!=0) {
            // Capture once before the next external permission-check call.
            SGOffset begin=read_mode_==2 ? index_cache_[local_v]:ix[0];
            SGOffset end=read_mode_==2 ? index_cache_[local_v+1]:ix[1];
            if(begin<0 || end<begin || end>partitions_[local_node_].num_local_edges)abort();
            auto n=pgas_ptr_add(partitions_[local_node_].neighbors_ptr,begin*sizeof(DestT));
            auto first=(DestT*)pgas_local_checked(pgas_ctx_,n,(end-begin)*sizeof(DestT),1);
            return Neighborhood(first,first+(end-begin));
        }
        auto n=pgas_ptr_add(partitions_[local_node_].neighbors_ptr,ix[0]*sizeof(DestT));''')
    replace('    std::vector<SGOffset> local_index_;', '''    int read_mode_=0;
    std::vector<SGOffset> index_cache_;
    std::vector<SGOffset> local_index_;''')
    replace('    void Release() {', '    void Release() {\n        EndReadPhase();')
    path.write_text(text)

if __name__=='__main__':
    import sys
    patch_graph(sys.argv[1])
