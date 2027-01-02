# RouterOS 6.x - Monitor generico de consumo por clientes DHCP.
# Instalacion nueva: no usar coexistiendo con colas HOME u otro monitor.
# Revisar Simple Queues, FastTrack y recursos. Hacer backup y Safe Mode.
# Umbral: mas de 750000000 bytes combinados/min por cinco muestras.
# Techo de nuevas colas: 1 Gbps por sentido. No mide trafico que no cruza el router.
# Sin datos reales ni tokens.
:if ([:len [/system script find where name~"^LAB-TRAFFIC-"]]>0) do={:error "Scripts existentes: usar la migracion correspondiente"}
:if ([:len [/system scheduler find where name="LAB-TRAFFIC-MONITOR"]]>0) do={:error "Scheduler existente: revisar antes de importar"}
/system script add name=LAB-TRAFFIC-SYNC policy=read,write,test source={
    :foreach q in=[/queue simple find where comment~"^LAB-TRAFFIC-"] do={
        :local c [/queue simple get $q comment]
        :local m [:pick $c 12 [:len $c]]
        :if ([:len [/ip dhcp-server lease find where mac-address=$m and status=bound]]=0) do={
            :if (![/queue simple get $q disabled]) do={/queue simple disable $q}
        }
    }
    :foreach l in=[/ip dhcp-server lease find where status=bound] do={
        :local m [/ip dhcp-server lease get $l mac-address]
        :local a [/ip dhcp-server lease get $l address]
        :local h [:tostr [/ip dhcp-server lease get $l host-name]]
        :local c ("LAB-TRAFFIC-".$m)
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
            :if ([:len $q]!=1) do={:log warning ("LAB-TRAFFIC: comentario duplicado ".$c)} else={
                :if ([/queue simple get $q name]!=$nombre) do={/queue simple set $q name=$nombre}
                :if ([:tostr [/queue simple get $q target]]!=($a."/32")) do={/queue simple set $q target=($a."/32")}
                :if ([/queue simple get $q disabled]) do={/queue simple enable $q}
            }
        }
    }
}
/system script add name=LAB-TRAFFIC-ALERT policy=read,write,policy,test source={
    :global LABprev
    :global LABhits
    :global LABtarget
    :global LABactive
    :global LABAlertText
    :if ([:typeof $LABprev]!="array") do={:set LABprev [:toarray ""]}
    :if ([:typeof $LABhits]!="array") do={:set LABhits [:toarray ""]}
    :if ([:typeof $LABtarget]!="array") do={:set LABtarget [:toarray ""]}
    :if ([:typeof $LABactive]!="array") do={:set LABactive [:toarray ""]}
    :foreach q in=[/queue simple find where comment~"^LAB-TRAFFIC-"] do={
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
                :local p ($LABprev->$k)
                :local prevN ($LABhits->$k)
                :if ([:typeof $prevN]="num") do={:set n $prevN}
                # No comparar si cambió el target, hubo pausa o reinicio de contador.
                :if (([:typeof $p]="num") and $isActive and (($LABactive->$k)=true) and (($LABtarget->$k)=$dest)) do={
                    :if (($t>=$p) and (($t-$p)>750000000)) do={:set n ($n+1)} else={:set n 0}
                } else={:set n 0}
                :set ($LABprev->$k) $t
                :set ($LABhits->$k) $n
                :set ($LABtarget->$k) $dest
                :set ($LABactive->$k) $isActive
                :if ($n=5) do={
                    :set LABAlertText ("LAB-HIGH-TRAFFIC ".$nombre." ".$dest." >100Mbps 5min")
                    :log warning $LABAlertText
                    :if ([:len [/system script find where name="LAB-TELEGRAM"]]>0) do={
                        :do {/system script run LAB-TELEGRAM} on-error={:log warning "LAB-TELEGRAM failed"}
                    }
                }
            } else={:set ($LABhits->$k) 0; :set ($LABactive->$k) false}
        } else={:set ($LABhits->$k) 0; :set ($LABactive->$k) false}
    }
}
/system scheduler add name=LAB-TRAFFIC-MONITOR interval=1m start-time=startup on-event="/system script run LAB-TRAFFIC-SYNC; /system script run LAB-TRAFFIC-ALERT" policy=read,write,policy,test disabled=yes
# Ejecutar SYNC, verificar colas y navegacion; ejecutar ALERT para iniciar baseline.
# Habilitar el scheduler solo tras revisar resultados. No ejecutar ALERT en paralelo.
# Telegram es opcional; ver notificaciones-telegram-lab.rsc y TELEGRAM.md.
