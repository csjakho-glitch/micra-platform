-- Run only in the disposable local validation database after the candidate schema.
\set ON_ERROR_STOP on
begin;

insert into auth.users(id,email) values
 ('00000000-0000-0000-0000-000000000004','other@example.invalid')
on conflict (id) do nothing;

insert into micra_engineering.engineering_projects
 (id, project_code, project_name, farm_id, created_by)
values
 ('10000000-0000-0000-0000-000000000001','LOCAL-P-001','Local project one','20000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-000000000001'),
 ('10000000-0000-0000-0000-000000000002','LOCAL-P-002','Local project two','20000000-0000-0000-0000-000000000002','00000000-0000-0000-0000-000000000001');

insert into micra_engineering.design_revisions
 (id, project_id, revision_no, prepared_by)
values
 ('30000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000001',1,'00000000-0000-0000-0000-000000000001');

insert into micra_engineering.quantity_items
 (design_revision_id,item_code,description,work_section,unit,quantity,measurement_method,prepared_by)
values
 ('30000000-0000-0000-0000-000000000001','EARTH-001','Embankment fill','earthwork','m3',120.5,'cross-section AEA',
  '00000000-0000-0000-0000-000000000001');

do $test$
begin
  begin
    insert into micra_engineering.cost_estimate_revisions
      (project_id, design_revision_id, revision_no, prepared_by)
    values
      ('10000000-0000-0000-0000-000000000002',
       '30000000-0000-0000-0000-000000000001',1,
       '00000000-0000-0000-0000-000000000001');
    raise exception 'FAIL: cross-project cost/design link was accepted';
  exception when foreign_key_violation then
    raise notice 'PASS: cross-project cost/design link rejected';
  end;

  begin
    insert into micra_engineering.deliverables
      (project_id, design_revision_id, deliverable_type, storage_bucket, storage_path, created_by)
    values
      ('10000000-0000-0000-0000-000000000002',
       '30000000-0000-0000-0000-000000000001','drawing_2d','engineering','wrong-project/drawing.zip',
       '00000000-0000-0000-0000-000000000001');
    raise exception 'FAIL: cross-project deliverable link was accepted';
  exception when check_violation or foreign_key_violation then
    raise notice 'PASS: cross-project deliverable link rejected';
  end;

  begin
    insert into micra_engineering.design_revisions
      (project_id, revision_no, design_status, prepared_by, reviewed_by, reviewed_at, approved_by, approved_at)
    values
      ('10000000-0000-0000-0000-000000000001',99,'approved',
       '00000000-0000-0000-0000-000000000001',
       '00000000-0000-0000-0000-000000000003',now(),
       '00000000-0000-0000-0000-000000000002',now());
    raise exception 'FAIL: direct approved insert was accepted';
  exception when check_violation then
    raise notice 'PASS: direct approved insert rejected';
  end;

  begin
    insert into micra_engineering.quantity_items
      (design_revision_id,item_code,description,work_section,unit,quantity,measurement_method,prepared_by)
    values
      ('30000000-0000-0000-0000-000000000001','BAD','Bad quantity','earthwork','m3',-1,'test',
       '00000000-0000-0000-0000-000000000001');
    raise exception 'FAIL: negative quantity was accepted';
  exception when check_violation then
    raise notice 'PASS: negative quantity rejected';
  end;
end
$test$;

-- A revision must follow draft -> submitted -> reviewed -> approved.
do $transition$
begin
  begin
    update micra_engineering.design_revisions
    set design_status='approved',
        reviewed_by='00000000-0000-0000-0000-000000000003',
        reviewed_at=now(),
        approved_by='00000000-0000-0000-0000-000000000002',
        approved_at=now()
    where id='30000000-0000-0000-0000-000000000001';
    raise exception 'FAIL: draft-to-approved transition was accepted';
  exception when check_violation then
    raise notice 'PASS: invalid draft-to-approved transition rejected';
  end;
end
$transition$;

update micra_engineering.design_revisions
set design_status='submitted', submitted_at=now()
where id='30000000-0000-0000-0000-000000000001';
update micra_engineering.design_revisions
set design_status='reviewed',
    reviewed_by='00000000-0000-0000-0000-000000000003',
    reviewed_at=now()
where id='30000000-0000-0000-0000-000000000001';
update micra_engineering.design_revisions
set design_status='approved',
    approved_by='00000000-0000-0000-0000-000000000002',
    approved_at=now()
where id='30000000-0000-0000-0000-000000000001';

insert into micra_engineering.cost_estimate_revisions
 (project_id,design_revision_id,revision_no,prepared_by)
values
 ('10000000-0000-0000-0000-000000000001',
  '30000000-0000-0000-0000-000000000001',1,
  '00000000-0000-0000-0000-000000000001');
update micra_engineering.cost_estimate_revisions
set estimate_status='submitted'
where project_id='10000000-0000-0000-0000-000000000001' and revision_no=1;
update micra_engineering.cost_estimate_revisions
set estimate_status='reviewed',
    reviewed_by='00000000-0000-0000-0000-000000000003',
    reviewed_at=now()
where project_id='10000000-0000-0000-0000-000000000001' and revision_no=1;
update micra_engineering.cost_estimate_revisions
set estimate_status='approved',
    approved_by='00000000-0000-0000-0000-000000000002',
    approved_at=now()
where project_id='10000000-0000-0000-0000-000000000001' and revision_no=1;

insert into micra_engineering.deliverables
 (project_id,design_revision_id,deliverable_type,storage_bucket,storage_path,created_by)
values
 ('10000000-0000-0000-0000-000000000001',
  '30000000-0000-0000-0000-000000000001','drawing_2d','engineering','project-one/final-drawing.zip',
  '00000000-0000-0000-0000-000000000001');
insert into micra_engineering.deliverables
 (project_id,cost_estimate_revision_id,deliverable_type,storage_bucket,storage_path,created_by)
select project_id,id,'rab','engineering','project-one/final-rab.zip',
       '00000000-0000-0000-0000-000000000001'
from micra_engineering.cost_estimate_revisions
where project_id='10000000-0000-0000-0000-000000000001' and revision_no=1;

do $immutability$
begin
  begin
    update micra_engineering.design_revisions set technical_notes='tampered'
    where id='30000000-0000-0000-0000-000000000001';
    raise exception 'FAIL: approved design update was accepted';
  exception when sqlstate '55000' then
    raise notice 'PASS: approved design update rejected';
  end;

  begin
    delete from micra_engineering.design_revisions
    where id='30000000-0000-0000-0000-000000000001';
    raise exception 'FAIL: approved design delete was accepted';
  exception when sqlstate '55000' then
    raise notice 'PASS: approved design delete rejected';
  end;
end
$immutability$;

do $qto_immutable$
begin
  begin
    update micra_engineering.quantity_items set quantity=999
    where item_code='EARTH-001';
    raise exception 'FAIL: approved design QTO update was accepted';
  exception when sqlstate '55000' then
    raise notice 'PASS: QTO update on approved design rejected';
  end;
  begin
    delete from micra_engineering.quantity_items where item_code='EARTH-001';
    raise exception 'FAIL: approved design QTO delete was accepted';
  exception when sqlstate '55000' then
    raise notice 'PASS: QTO delete on approved design rejected';
  end;
end
$qto_immutable$;

do $deliverable_immutable$
declare
  v_id uuid;
begin
  select id into v_id from micra_engineering.deliverables
  where storage_path='project-one/final-drawing.zip';
  begin
    update micra_engineering.deliverables set storage_path='tampered.zip' where id=v_id;
    raise exception 'FAIL: deliverable update was accepted';
  exception when sqlstate '55000' then
    raise notice 'PASS: deliverable update rejected';
  end;
  begin
    delete from micra_engineering.deliverables where id=v_id;
    raise exception 'FAIL: deliverable delete was accepted';
  exception when sqlstate '55000' then
    raise notice 'PASS: deliverable delete rejected';
  end;
end
$deliverable_immutable$;

insert into micra_engineering.activity_events
 (project_id,actor_user_id,event_key,entity_type,after_state)
values
 ('10000000-0000-0000-0000-000000000001',
  '00000000-0000-0000-0000-000000000002',
  'local.test','engineering_project','{"ok":true}'::jsonb);

do $append_only$
declare
  v_id uuid;
begin
  select id into v_id from micra_engineering.activity_events where event_key='local.test';
  begin
    update micra_engineering.activity_events set reason='tampered' where id=v_id;
    raise exception 'FAIL: activity update was accepted';
  exception when sqlstate '55000' then
    raise notice 'PASS: activity update rejected';
  end;
  begin
    delete from micra_engineering.activity_events where id=v_id;
    raise exception 'FAIL: activity delete was accepted';
  exception when sqlstate '55000' then
    raise notice 'PASS: activity delete rejected';
  end;
end
$append_only$;

-- Confirm backend role has expected read/write access, but no event mutation.
do $privileges$
begin
  if has_table_privilege('micra_engineering_service','micra_engineering.engineering_projects','INSERT') is not true then
    raise exception 'FAIL: backend INSERT grant missing';
  end if;
  if has_table_privilege('micra_engineering_service','micra_engineering.activity_events','UPDATE') then
    raise exception 'FAIL: backend UPDATE grant exists on append-only events';
  end if;
  if has_table_privilege('authenticated','micra_engineering.engineering_projects','SELECT') then
    raise exception 'FAIL: authenticated has direct schema table access';
  end if;
  raise notice 'PASS: least-privilege grant assertions';
end
$privileges$;

rollback;
