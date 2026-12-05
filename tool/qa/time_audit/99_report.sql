select case when ok then 'OK  ' else 'FAIL' end||' ['||sev||'] '||code||' '||name||case when ok then '' else '  => '||detail end
from audit_result order by id;
rollback;
