namespace eval pcie8x8x {
  variable loaded 0
  variable design_files [dict create]
  variable memory_files [list]
  variable quartus_install_dir ""
  variable sim_source_map [dict create]
  variable sim_source_map_root ""
  variable seen_files
  variable seen_decls
  array set seen_files {}
  array set seen_decls {}

  proc _collect_hdl_files {dir} {
    set files [list]
    foreach item [glob -nocomplain -directory $dir *] {
      if {[file isdirectory $item]} {
        set files [concat $files [_collect_hdl_files $item]]
      } else {
        set ext [string tolower [file extension $item]]
        if {$ext in {.v .sv .vo}} {
          lappend files [file normalize $item]
        }
      }
    }
    return $files
  }

  proc _build_sim_source_map {} {
    variable quartus_install_dir
    variable sim_source_map
    variable sim_source_map_root

    if {$quartus_install_dir eq ""} {
      return
    }

    set ip_root [file normalize [file join $quartus_install_dir ../ip/altera]]
    if {$sim_source_map_root eq $ip_root} {
      return
    }

    set sim_source_map [dict create]
    set sim_source_map_root $ip_root

    # Preference order matters: use Synopsys-specific models first, then
    # intelfpga models that include Synopsys protection keys, then generic RTL.
    set roots [list \
      [file join $ip_root intel_pcie mcdma src synopsys] \
      [file join $ip_root intel_pcie mcdma src intelfpga] \
      [file join $ip_root intel_pcie mcdma src] \
      [file join $ip_root intel_rtile pcie common rtl intelfpga] \
      [file join $ip_root intel_rtile common rtl intelfpga] \
      [file join $ip_root intel_rtile direct rtl intelfpga] \
      [file join $ip_root intel_rtile pcie toolkit rtl intelfpga] \
      [file join $ip_root subsystems pcie_ss rtl synopsys] \
      [file join $ip_root subsystems pcie_ss rtl intelfpga] \
      [file join $ip_root subsystems intel_pcie_ss_axi rtl intelfpga] \
    ]

    foreach root $roots {
      if {![file isdirectory $root]} {
        continue
      }
      foreach file [_collect_hdl_files $root] {
        set tail [file tail $file]
        if {![dict exists $sim_source_map $tail]} {
          dict set sim_source_map $tail $file
        }
      }
    }
  }

  proc _resolve_design_file {path} {
    variable sim_source_map

    if {[string first "/pcie8x8x_intel_pcie_rtile_mcdma_0/" $path] < 0} {
      return $path
    }

    _build_sim_source_map
    set tail [file tail $path]
    if {[dict exists $sim_source_map $tail]} {
      return [dict get $sim_source_map $tail]
    }
    return $path
  }

  proc _hdl_declarations {path} {
    if {![file exists $path]} {
      return [list]
    }

    set fh [open $path r]
    set text [read $fh]
    close $fh

    set declarations [list]
    foreach line [split $text "\n"] {
      if {[regexp {^[ \t]*(module|macromodule|interface|package|primitive|program)[ \t]+([A-Za-z_][A-Za-z0-9_$]*)} $line -> kind name]} {
        lappend declarations "$kind:$name"
      }
    }
    return [lsort -unique $declarations]
  }

  proc _remember_file {kind path} {
    variable design_files
    variable memory_files
    variable seen_files
    variable seen_decls

    if {$path eq ""} {
      return
    }

    set path [file normalize $path]
    set ext [string tolower [file extension $path]]

    if {$kind eq "design"} {
      set path [_resolve_design_file $path]
      set ext [string tolower [file extension $path]]
    }

    set key "$kind:$path"
    if {[info exists seen_files($key)]} {
      return
    }
    set seen_files($key) 1

    if {$kind eq "design"} {
      if {$ext ni {.v .sv .vo}} {
        return
      }
      set declarations [_hdl_declarations $path]
      if {[llength $declarations] > 0} {
        set all_seen 1
        foreach declaration $declarations {
          if {![info exists seen_decls($declaration)]} {
            set all_seen 0
          }
        }
        if {$all_seen} {
          return
        }
        foreach declaration $declarations {
          set seen_decls($declaration) $path
        }
      }
      set index [dict size $design_files]
      set incdir [file dirname $path]
      dict set design_files "[file tail $path]#$index" "\"+incdir+$incdir\" $path"
    } elseif {$kind eq "memory"} {
      if {$ext ni {.mif .hex .dat .rom}} {
        return
      }
      lappend memory_files $path
    }
  }

  proc _set_global_assignment {args} {
    set name_index [lsearch -exact $args "-name"]
    if {$name_index < 0 || $name_index + 1 >= [llength $args]} {
      return
    }

    set assignment_name [lindex $args [expr {$name_index + 1}]]
    set path [lindex $args end]

    switch -- $assignment_name {
      VERILOG_FILE -
      SYSTEMVERILOG_FILE {
        _remember_file design $path
      }
      SOURCE_FILE {
        set ext [string tolower [file extension $path]]
        if {$ext in {.v .sv .vo}} {
          _remember_file design $path
        } elseif {$ext in {.mif .hex .dat .rom}} {
          _remember_file memory $path
        }
      }
    }
  }

  proc _ignore_assignment {args} {
    return
  }

  proc _install_assignment_alias {name} {
    set saved "::pcie8x8x::_saved_$name"
    set existed [llength [info commands ::$name]]
    if {$existed} {
      rename ::$name $saved
    }
    if {$name eq "set_global_assignment"} {
      interp alias {} ::$name {} ::pcie8x8x::_set_global_assignment
    } else {
      interp alias {} ::$name {} ::pcie8x8x::_ignore_assignment
    }
    return $existed
  }

  proc _restore_assignment_alias {name existed} {
    rename ::$name {}
    if {$existed} {
      rename ::pcie8x8x::_saved_$name ::$name
    }
  }

  proc _load_qips {QSYS_SIMDIR {QUARTUS_INSTALL_DIR ""}} {
    variable loaded
    variable quartus_install_dir

    if {$loaded} {
      return
    }
    set loaded 1
    set quartus_install_dir $QUARTUS_INSTALL_DIR

    set project_root [file normalize [file join $QSYS_SIMDIR ../..]]
    set qips [list [file join $project_root pcie8x8x pcie8x8x.qip]]
    foreach qip [lsort [glob -nocomplain [file join $project_root ip pcie8x8x * *.qip]]] {
      lappend qips $qip
    }

    set had_quartus [info exists ::quartus(qip_path)]
    if {$had_quartus} {
      set old_qip_path $::quartus(qip_path)
    }

    set saved_set_global_assignment [_install_assignment_alias set_global_assignment]
    set saved_set_instance_assignment [_install_assignment_alias set_instance_assignment]

    foreach qip $qips {
      if {[file exists $qip]} {
        set ::quartus(qip_path) [file dirname $qip]
        source $qip
      }
    }

    _restore_assignment_alias set_instance_assignment $saved_set_instance_assignment
    _restore_assignment_alias set_global_assignment $saved_set_global_assignment

    if {$had_quartus} {
      set ::quartus(qip_path) $old_qip_path
    } else {
      unset -nocomplain ::quartus(qip_path)
    }
  }

  proc get_memory_files {QSYS_SIMDIR QUARTUS_INSTALL_DIR} {
    variable memory_files
    _load_qips $QSYS_SIMDIR $QUARTUS_INSTALL_DIR
    return $memory_files
  }

  proc get_common_design_files {QSYS_SIMDIR} {
    return [dict create]
  }

  proc get_design_files {QSYS_SIMDIR QUARTUS_INSTALL_DIR} {
    variable design_files
    _load_qips $QSYS_SIMDIR $QUARTUS_INSTALL_DIR
    return $design_files
  }

  proc get_elab_options {SIMULATOR_TOOL_BITNESS} {
    return ""
  }

  proc get_sim_options {SIMULATOR_TOOL_BITNESS} {
    return ""
  }

  proc get_env_variables {SIMULATOR_TOOL_BITNESS} {
    return [dict create "LD_LIBRARY_PATH" [dict create]]
  }

  proc get_dpi_libraries {QSYS_SIMDIR} {
    return [dict create]
  }
}
