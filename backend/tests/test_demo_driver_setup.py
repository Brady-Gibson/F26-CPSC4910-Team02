from scripts.prepare_demo_driver import prepare


def test_demo_driver_setup_is_repeatable_and_recoverable(client, db):
    cur = db.cursor()
    cur.execute("""INSERT INTO SPONSOR_ORGANIZATION
                   (sponsor_id,sponsor_name,status,point_dollar_rate)
                   VALUES (910002,'Blue Ridge Haulers','ACTIVE',0.02)""")
    answers = ["demo otter", "demo academy"]
    iterator = iter(answers)
    assert prepare(lambda _: next(iterator))
    cur.execute("""UPDATE DRIVER_SPONSOR SET current_points=650
                   WHERE driver_id=900003 AND sponsor_id=910002""")
    assert not prepare(lambda _: next(iterator))
    cur.execute("""SELECT sponsor_id,current_points FROM DRIVER_SPONSOR
                   WHERE driver_id=900003 AND participation_status='ACTIVE'""")
    balances = dict(cur.fetchall())
    assert 900001 in balances and balances[910002] == 650
    assert client.post('/api/security-questions/lookup', json={'username':'testdriver'}).json['configured']
    verified = client.post('/api/security-questions/verify', json={'username':'testdriver','answers':answers})
    assert verified.status_code == 200 and verified.json['token']
    cur.close()
