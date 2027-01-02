# RouterOS 6.x: generic Telegram notifications add-on for an existing HOME monitor.
# Adapt and verify in a lab before production. No routes, NAT, queues or Netwatch scripts are changed.
# Create HOME-TELEGRAM-PRIVATE.txt locally: TOKEN|CHAT_ID (ASCII, single line, no trailing newline).
# Do not publish or export the credential file. HTTPS verification is mandatory.
# Before importing, ensure the existing monitor has been installed and reviewed.
# New schedulers are disabled. Test using TELEGRAM.md before enabling them.
:if ([:len [/file find where name="HOME-TELEGRAM-PRIVATE.txt"]]!=1) do={:error "Create private credentials file first"};
:if ([:len [/system script find where name="HOME-TRAFFIC-ALERT"]]!=1) do={:error "Install traffic monitor first"};
:if ([:len [/system scheduler find where name="HOME-TRAFFIC-MONITOR"]]!=1) do={:error "Traffic scheduler missing"};
:if ([:len [/tool netwatch find where comment~"^HOME-WATCH-" and disabled=no]]=0) do={:error "No enabled WAN probes found"};
:if ([:len [/system script find where name="HOME-TELEGRAM"]]!=0) do={:error "Existing Telegram sender: review manually, do not overwrite"};
:if ([:len [/system script find where name="HOME-WAN-ALERT"]] != 0) do={:error "HOME-WAN-ALERT exists"};
:if ([:len [/system script find where name="HOME-USAGE-REPORT"]] != 0) do={:error "HOME-USAGE-REPORT exists"};
:if ([:len [/system scheduler find where name="HOME-WAN-MONITOR"]] != 0) do={:error "HOME-WAN-MONITOR exists"};
:if ([:len [/system scheduler find where name="HOME-USAGE-MONITOR"]] != 0) do={:error "HOME-USAGE-MONITOR exists"};
/system script add name=HOME-TELEGRAM policy=read,write,policy,test source={
 :global HOMEAlertText;
 :if ([:len [:tostr $HOMEAlertText]]=0) do={:error "Empty notification"};
 :local sendTelegram do={
 :local message ("MikroTik Home - ".[:tostr $1]);
 :local cfg [/file get [find where name="HOME-TELEGRAM-PRIVATE.txt"] contents];
 :local sep [:find $cfg "|"];
 :if ([:typeof $sep]!="num") do={:error "HOME Telegram config missing"};
 :local safe "";
 :local good "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._";
 :for i from=0 to=([:len $message]-1) do={
  :local ch [:pick $message $i ($i+1)];
  :if ([:typeof [:find $good $ch]]="num") do={:set safe ($safe.$ch)} else={
   :if ($ch=" ") do={:set safe ($safe."%20")} else={
    :if ($ch=":") do={:set safe ($safe."%3A")} else={
     :if ($ch="/") do={:set safe ($safe."%2F")} else={
      :if ($ch="\0A") do={:set safe ($safe."%0A")} else={:if ($ch=">") do={:set safe ($safe."%3E")} else={:set safe ($safe."_")}}
     }
    }
   }
  }
 };
 /tool fetch url=("https://api.telegram.org/bot".[:pick $cfg 0 $sep]."/sendMessage\3Fchat_id=".[:pick $cfg ($sep+1) [:len $cfg]]."&text=".$safe) check-certificate=yes keep-result=no;
};
 :do {$sendTelegram $HOMEAlertText; :log info "HOME-TELEGRAM message sent"} on-error={:log warning "HOME-TELEGRAM send failed"; :error "HOME-TELEGRAM send failed"};
};
/system script add name=HOME-WAN-ALERT policy=read,write,policy,test source={
:global HOMEWanStates;
:global HOMEWanPending;
:global HOMEWanTest;
:if ([:typeof $HOMEWanStates]!="array") do={:set HOMEWanStates [:toarray ""]};
:if ([:typeof $HOMEWanPending]!="array") do={:set HOMEWanPending [:toarray ""]};
:local sendTelegram do={
 :local message ("MikroTik Home - ".[:tostr $1]);
 :local cfg [/file get [find where name="HOME-TELEGRAM-PRIVATE.txt"] contents];
 :local sep [:find $cfg "|"];
 :if ([:typeof $sep]!="num") do={:error "HOME Telegram config missing"};
 :local safe "";
 :local good "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._";
 :for i from=0 to=([:len $message]-1) do={
  :local ch [:pick $message $i ($i+1)];
  :if ([:typeof [:find $good $ch]]="num") do={:set safe ($safe.$ch)} else={
   :if ($ch=" ") do={:set safe ($safe."%20")} else={
    :if ($ch=":") do={:set safe ($safe."%3A")} else={
     :if ($ch="/") do={:set safe ($safe."%2F")} else={
      :if ($ch="\0A") do={:set safe ($safe."%0A")} else={:set safe ($safe."_")}
     }
    }
   }
  }
 };
 /tool fetch url=("https://api.telegram.org/bot".[:pick $cfg 0 $sep]."/sendMessage\3Fchat_id=".[:pick $cfg ($sep+1) [:len $cfg]]."&text=".$safe) check-certificate=yes keep-result=no;
};
:local available false;
:foreach n in=[/tool netwatch find where comment~"^HOME-WATCH-" and disabled=no] do={
 :local key [/tool netwatch get $n comment];
 :local state [/tool netwatch get $n status];
 :local old ($HOMEWanStates->$key);
 :if ($state="up") do={:set available true; :set ($HOMEWanStates->$key) "up"};
 :if ($state="down") do={
  :if ($old!="down") do={
   :local msg ("ALERTA CAIDA INTERNET ". $key ." - ".[/system clock get date]." ".[/system clock get time]);
   :set ($HOMEWanPending->$key) $msg;
   :log warning $msg;
  };
  :set ($HOMEWanStates->$key) "down";
 };
};
:if ($available) do={
 :foreach key,msg in=$HOMEWanPending do={
  :if ([:len $msg]>0) do={
   :do {$sendTelegram $msg; :set ($HOMEWanPending->$key) ""; :log info "HOME-WAN-ALERT sent"} on-error={:log warning "HOME-WAN-ALERT delivery pending"};
  };
 };
};
:if ($HOMEWanTest=true) do={:set HOMEWanTest false; :do {$sendTelegram "PRUEBA ALERTA CAIDA INTERNET - SIN CORTE REAL"; :log info "HOME-WAN-ALERT test sent"} on-error={:log warning "HOME-WAN-ALERT test failed"}};

};
/system script add name=HOME-USAGE-REPORT policy=read,write,policy,test source={
:global HOMEUsagePrev;
:global HOMEUsageTotals;
:global HOMEUsageNames;
:global HOMEUsageStart;
:global HOMEUsageTest;
:local now [/system resource get uptime];
:local first false;
:if ([:typeof $HOMEUsageStart]!="time") do={
 :set HOMEUsageStart $now; :set HOMEUsagePrev [:toarray ""]; :set HOMEUsageTotals [:toarray ""]; :set HOMEUsageNames [:toarray ""]; :set first true;
};
:foreach q in=[/queue simple find where comment~"^HOME-TRAFFIC-"] do={
 :local key [/queue simple get $q comment];
 :local b [:tostr [/queue simple get $q bytes]];
 :local slash [:find $b "/"];
 :if ([:typeof $slash]="num") do={
  :local curr ([:tonum [:pick $b 0 $slash]]+[:tonum [:pick $b ($slash+1) [:len $b]]]);
  :local prev ($HOMEUsagePrev->$key);
  :local accum ($HOMEUsageTotals->$key);
  :if ([:typeof $accum]!="num") do={:set accum 0};
  :local delta 0;
  :if (!$first) do={
   :if ([:typeof $prev]="num") do={:if ($curr>=$prev) do={:set delta ($curr-$prev)} else={:set delta $curr}} else={:set delta $curr};
  };
  :set ($HOMEUsagePrev->$key) $curr;
  :set ($HOMEUsageTotals->$key) ($accum+$delta);
  :set ($HOMEUsageNames->$key) [/queue simple get $q name];
 };
};
:if (($HOMEUsageTest=true) or (($now-$HOMEUsageStart)>=4h)) do={
 :local test ($HOMEUsageTest=true);
 :set HOMEUsageTest false;
 :local sendTelegram do={
 :local message ("MikroTik Home - ".[:tostr $1]);
 :local cfg [/file get [find where name="HOME-TELEGRAM-PRIVATE.txt"] contents];
 :local sep [:find $cfg "|"];
 :if ([:typeof $sep]!="num") do={:error "HOME Telegram config missing"};
 :local safe "";
 :local good "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._";
 :for i from=0 to=([:len $message]-1) do={
  :local ch [:pick $message $i ($i+1)];
  :if ([:typeof [:find $good $ch]]="num") do={:set safe ($safe.$ch)} else={
   :if ($ch=" ") do={:set safe ($safe."%20")} else={
    :if ($ch=":") do={:set safe ($safe."%3A")} else={
     :if ($ch="/") do={:set safe ($safe."%2F")} else={
      :if ($ch="\0A") do={:set safe ($safe."%0A")} else={:set safe ($safe."_")}
     }
    }
   }
  }
 };
 /tool fetch url=("https://api.telegram.org/bot".[:pick $cfg 0 $sep]."/sendMessage\3Fchat_id=".[:pick $cfg ($sep+1) [:len $cfg]]."&text=".$safe) check-certificate=yes keep-result=no;
};
 :local fmt do={
  :local b $1; :local whole ($b/1000000); :local frac (($b/10000)%100);
  :if ($frac<10) do={:return ($whole.".0".$frac." MB")};
  :return ($whole.".".$frac." MB");
 };
 :local header ("RESUMEN CONSUMO - ".[:tostr ($now-$HOMEUsageStart)]." - subida y bajada");
 :if ($test) do={:set header ("PRUEBA ".$header)};
 :local body $header;
 :local total 0;
 :local page 1;
 :local ok true;
 :foreach key,value in=$HOMEUsageTotals do={
  :set total ($total+$value);
  :local line ("\0A".($HOMEUsageNames->$key).": ".[$fmt $value]);
  :if (([:len $body]+[:len $line])>650) do={
   :if ($ok) do={:do {$sendTelegram ($body."\0APagina ".$page); :set page ($page+1)} on-error={:set ok false}};
   :set body $header;
  };
  :set body ($body.$line);
 };
 :if ($ok) do={:do {$sendTelegram ($body."\0ATOTAL: ".[$fmt $total]."\0APagina ".$page); :log info "HOME-USAGE-REPORT sent"} on-error={:set ok false}};
 :if ($ok) do={
  :if (!$test) do={:foreach key,value in=$HOMEUsageTotals do={:set ($HOMEUsageTotals->$key) 0}; :set HOMEUsageStart $now};
 } else={:log warning "HOME-USAGE-REPORT delivery pending"};
};

};
/system scheduler add name=HOME-WAN-MONITOR interval=30s start-time=startup policy=read,write,policy,test disabled=yes on-event="/system script run HOME-WAN-ALERT";
/system scheduler add name=HOME-USAGE-MONITOR interval=1m start-time=startup policy=read,write,policy,test disabled=yes on-event="/system script run HOME-USAGE-REPORT";
