# Actualizacion en sitio de los scripts HOME existentes, RouterOS 6.x.
# Antes: respaldo privado, pausar el scheduler de consumo y esperar fin de su job.
# No crea colas al importar ni cambia sus limites, rutas, NAT o firewall.
# Despues: ejecutar SYNC y ALERT una vez y reactivar el scheduler de 1 minuto.
:if (([:len [/system script find where name="HOME-TRAFFIC-ALERT"]]!=1) or ([:len [/system script find where name="HOME-TRAFFIC-SYNC"]]!=1)) do={:error "Se requieren ambos scripts existentes"}
:if ([:len [/system scheduler find where name="HOME-TRAFFIC-MONITOR" and disabled=no]]>0) do={:error "Pausar primero el scheduler de consumo"}
/system script set [find where name="HOME-TRAFFIC-ALERT"] policy=read,write,policy,test source={
    :global HOMEprev
    :global HOMEhits
    :global HOMEtarget
    :global HOMEactive
    :global HOMEAlertText
    :if ([:typeof $HOMEprev]!="array") do={:set HOMEprev [:toarray ""]}
    :if ([:typeof $HOMEhits]!="array") do={:set HOMEhits [:toarray ""]}
    :if ([:typeof $HOMEtarget]!="array") do={:set HOMEtarget [:toarray ""]}
    :if ([:typeof $HOMEactive]!="array") do={:set HOMEactive [:toarray ""]}
    :foreach q in=[/queue simple find where comment~"^HOME-TRAFFIC-"] do={
        :local k [/queue simple get $q comment]
        :local nombre [/queue simple get $q name]
        :local dest [:tostr [/queue simple get $q target]]
        :local isActive (![/queue simple get $q disabled])
        :local b [:tostr [/queue simple get $q bytes]]
        :local s [:find $b "/"]
        :local n 0
        :if ([:typeof $s]="num") do={
            :local up [:tonum [:pick $b 0 $s]]
            :local down [:tonum [:pick $b ($s+1) [:len $b]]]
            :if (([:typeof $up]="num") and ([:typeof $down]="num")) do={
                :local t ($up+$down)
                :local p ($HOMEprev->$k)
                :local prevN ($HOMEhits->$k)
                :if ([:typeof $prevN]="num") do={:set n $prevN}
                # No comparar si cambió el target, hubo pausa o reinicio de contador.
                :if (([:typeof $p]="num") and $isActive and (($HOMEactive->$k)=true) and (($HOMEtarget->$k)=$dest)) do={
                    :if (($t>=$p) and (($t-$p)>750000000)) do={:set n ($n+1)} else={:set n 0}
                } else={:set n 0}
                :set ($HOMEprev->$k) $t
                :set ($HOMEhits->$k) $n
                :set ($HOMEtarget->$k) $dest
                :set ($HOMEactive->$k) $isActive
                :if ($n=5) do={
                    :set HOMEAlertText ("HOME-HIGH-TRAFFIC ".$nombre." ".$dest." >100Mbps 5min")
                    :log warning $HOMEAlertText
                    :if ([:len [/system script find where name="HOME-TELEGRAM"]]>0) do={
                        :do {/system script run HOME-TELEGRAM} on-error={:log warning "HOME-TELEGRAM failed"}
                    }
                }
            } else={:set ($HOMEhits->$k) 0; :set ($HOMEactive->$k) false}
        } else={:set ($HOMEhits->$k) 0; :set ($HOMEactive->$k) false}
    }
}
/system script set [find where name="HOME-TRAFFIC-SYNC"] source={
    :foreach q in=[/queue simple find where comment~"^HOME-TRAFFIC-"] do={
        :local c [/queue simple get $q comment]
        :local m [:pick $c 13 [:len $c]]
        :if ([:len [/ip dhcp-server lease find where mac-address=$m and status=bound]]=0) do={
            :if (![/queue simple get $q disabled]) do={/queue simple disable $q}
        }
    }
    :foreach l in=[/ip dhcp-server lease find where status=bound] do={
        :local m [/ip dhcp-server lease get $l mac-address]
        :local a [/ip dhcp-server lease get $l address]
        :local h [:tostr [/ip dhcp-server lease get $l host-name]]
        :local c ("HOME-TRAFFIC-".$m)
        :local q [/queue simple find where comment=$c]
        # Limitar y normalizar el hostname no confiable para el nombre de cola.
        :set h [:pick $h 0 48]
        :local allowed "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789._-"
        :local clean ""
        :if ([:len $h]>0) do={
            :for i from=0 to=([:len $h]-1) do={
                :local ch [:pick $h $i ($i+1)]
                :if ([:typeof [:find $allowed $ch]]="num") do={:set clean ($clean.$ch)} else={:set clean ($clean."_")}
            }
        }
        :if ([:len $clean]=0) do={:set clean "DESCONOCIDO"}
        :local nombre ($clean." - ".$m)
        :if ([:len $q]=0) do={
            /queue simple add name=$nombre target=($a."/32") max-limit=1G/1G comment=$c
        } else={
            :if ([:len $q]!=1) do={:log warning ("HOME-TRAFFIC: comentario duplicado ".$c)} else={
                :if ([/queue simple get $q name]!=$nombre) do={/queue simple set $q name=$nombre}
                :if ([:tostr [/queue simple get $q target]]!=($a."/32")) do={/queue simple set $q target=($a."/32")}
                :if ([/queue simple get $q disabled]) do={/queue simple enable $q}
            }
        }
    }
}

# Global state must persist between scheduled executions (RouterOS 6.x).
:if ([:len [/system scheduler find where name="HOME-TRAFFIC-MONITOR"]]=1) do={/system scheduler set [find where name="HOME-TRAFFIC-MONITOR"] policy=read,write,policy,test};
