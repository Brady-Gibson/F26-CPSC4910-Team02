"""Prepare the instructor's seeded driver without replaying the one-time demo seed."""
import sys
from getpass import getpass
from pathlib import Path

from dotenv import load_dotenv
from werkzeug.security import generate_password_hash

BACKEND = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(BACKEND))

from db import transaction
from security_questions import QUESTIONS, _normalize


def prompt_answer(question):
    answer = _normalize(getpass(f"{question} (private demo answer): "))
    if not 3 <= len(answer) <= 150:
        raise ValueError("Each answer must contain 3 to 150 characters.")
    if answer != _normalize(getpass("Confirm answer: ")):
        raise ValueError("Answers did not match.")
    return answer


def prepare(read_answer=prompt_answer):
    with transaction() as cur:
        cur.execute("""SELECT d.driver_id FROM DRIVER d JOIN USER_ACCOUNT u ON u.user_id=d.driver_id
                       WHERE d.driver_id=900003 AND u.username='testdriver' AND u.account_status='ACTIVE'
                       FOR UPDATE""")
        if not cur.fetchone():
            raise ValueError("The active seeded testdriver account is required.")
        cur.execute("""SELECT sponsor_id FROM SPONSOR_ORGANIZATION WHERE sponsor_id=910002
                       AND sponsor_name='Blue Ridge Haulers' AND status='ACTIVE' FOR SHARE""")
        if not cur.fetchone():
            raise ValueError("The active Blue Ridge Haulers demo organization is required.")
        cur.execute("""SELECT question_number FROM USER_SECURITY_QUESTION
                       WHERE user_id=900003 ORDER BY question_number FOR UPDATE""")
        numbers = [row["question_number"] for row in cur.fetchall()]
        if numbers and numbers != [1, 2]:
            raise ValueError("Incomplete recovery configuration. Review it in the driver's profile.")
        if not numbers:
            for number, question in enumerate(QUESTIONS[:2], 1):
                answer_hash = generate_password_hash(read_answer(question))
                cur.execute("""INSERT INTO USER_SECURITY_QUESTION
                               (user_id, question_number, question_text, answer_hash)
                               VALUES (900003,%s,%s,%s)""", (number, question, answer_hash))
        cur.execute("""INSERT INTO DRIVER_SPONSOR (driver_id, sponsor_id, participation_status)
                       VALUES (900003,910002,'ACTIVE')
                       ON DUPLICATE KEY UPDATE participation_status='ACTIVE'""")
    return not numbers


if __name__ == "__main__":
    load_dotenv(BACKEND / ".env")
    configured = prepare()
    print("Blue Ridge Haulers membership active. Recovery questions "
          + ("configured." if configured else "already configured."))
