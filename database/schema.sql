--
-- PostgreSQL database dump
--

\restrict ce1G6ev2xMZu9DQQhBFP3bd6SoeWgH1riPzv9kY6O22gwLPlexMsWAOXOgOtetT

-- Dumped from database version 18.1
-- Dumped by pg_dump version 18.1

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: taskpriority; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.taskpriority AS ENUM (
    'low',
    'medium',
    'high'
);


--
-- Name: taskstatus; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.taskstatus AS ENUM (
    'todo',
    'in_progress',
    'done'
);


SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: companion_profiles; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.companion_profiles (
    user_id character varying NOT NULL,
    settings json NOT NULL
);


--
-- Name: daily_chat_usage; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.daily_chat_usage (
    user_id character varying NOT NULL,
    day date NOT NULL,
    calls integer NOT NULL
);


--
-- Name: friendships; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.friendships (
    user_id character varying NOT NULL,
    friend_id character varying NOT NULL,
    id character varying NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: quest_members; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.quest_members (
    quest_id character varying NOT NULL,
    user_id character varying NOT NULL,
    status character varying(12) NOT NULL
);


--
-- Name: quests; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.quests (
    user_id character varying NOT NULL,
    title character varying(180) NOT NULL,
    id character varying NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: recovery_keys; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.recovery_keys (
    user_id character varying NOT NULL,
    digest character varying(64),
    revoked_before bigint NOT NULL
);


--
-- Name: task_assessments; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.task_assessments (
    task_id character varying NOT NULL,
    revision character varying(36) NOT NULL,
    prompt text NOT NULL,
    difficulty integer,
    reason text NOT NULL,
    attempts integer NOT NULL,
    next_attempt timestamp with time zone
);


--
-- Name: task_checklist_items; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.task_checklist_items (
    task_id character varying NOT NULL,
    id character varying(36) NOT NULL,
    title character varying(255) NOT NULL,
    "position" integer NOT NULL,
    done boolean NOT NULL
);


--
-- Name: task_plans; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.task_plans (
    task_id character varying NOT NULL,
    quest_id character varying,
    plan_on date,
    minutes integer NOT NULL,
    "position" integer NOT NULL,
    focus_note text NOT NULL
);


--
-- Name: task_routines; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.task_routines (
    task_id character varying NOT NULL,
    weekdays json NOT NULL,
    reminder character varying(5),
    original_day date
);


--
-- Name: tasks; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.tasks (
    user_id character varying NOT NULL,
    title character varying(255) NOT NULL,
    description text,
    status public.taskstatus NOT NULL,
    priority public.taskpriority NOT NULL,
    due_date timestamp with time zone,
    completed_at timestamp with time zone,
    id character varying NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: users; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.users (
    external_id character varying(255) NOT NULL,
    email character varying(255),
    display_name character varying(255),
    timezone character varying(64),
    auth_provider character varying(50) NOT NULL,
    password_hash character varying(255) NOT NULL,
    id character varying NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: workspace_changes; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.workspace_changes (
    user_id character varying NOT NULL,
    change_id character varying(36) NOT NULL,
    applied_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: companion_profiles pk_companion_profiles; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.companion_profiles
    ADD CONSTRAINT pk_companion_profiles PRIMARY KEY (user_id);


--
-- Name: daily_chat_usage pk_daily_chat_usage; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.daily_chat_usage
    ADD CONSTRAINT pk_daily_chat_usage PRIMARY KEY (user_id, day);


--
-- Name: friendships pk_friendships; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.friendships
    ADD CONSTRAINT pk_friendships PRIMARY KEY (id);


--
-- Name: quest_members pk_quest_members; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.quest_members
    ADD CONSTRAINT pk_quest_members PRIMARY KEY (quest_id, user_id);


--
-- Name: quests pk_quests; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.quests
    ADD CONSTRAINT pk_quests PRIMARY KEY (id);


--
-- Name: recovery_keys pk_recovery_keys; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.recovery_keys
    ADD CONSTRAINT pk_recovery_keys PRIMARY KEY (user_id);


--
-- Name: task_assessments pk_task_assessments; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.task_assessments
    ADD CONSTRAINT pk_task_assessments PRIMARY KEY (task_id);


--
-- Name: task_checklist_items pk_task_checklist_items; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.task_checklist_items
    ADD CONSTRAINT pk_task_checklist_items PRIMARY KEY (task_id, id);


--
-- Name: task_plans pk_task_plans; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.task_plans
    ADD CONSTRAINT pk_task_plans PRIMARY KEY (task_id);


--
-- Name: task_routines pk_task_routines; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.task_routines
    ADD CONSTRAINT pk_task_routines PRIMARY KEY (task_id);


--
-- Name: tasks pk_tasks; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tasks
    ADD CONSTRAINT pk_tasks PRIMARY KEY (id);


--
-- Name: users pk_users; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT pk_users PRIMARY KEY (id);


--
-- Name: workspace_changes pk_workspace_changes; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.workspace_changes
    ADD CONSTRAINT pk_workspace_changes PRIMARY KEY (user_id, change_id);


--
-- Name: friendships uq_friendship_user_friend; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.friendships
    ADD CONSTRAINT uq_friendship_user_friend UNIQUE (user_id, friend_id);


--
-- Name: users uq_users_email; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT uq_users_email UNIQUE (email);


--
-- Name: ix_friendships_friend_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_friendships_friend_id ON public.friendships USING btree (friend_id);


--
-- Name: ix_friendships_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_friendships_user_id ON public.friendships USING btree (user_id);


--
-- Name: ix_quests_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_quests_user_id ON public.quests USING btree (user_id);


--
-- Name: ix_task_assessments_next_attempt; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_task_assessments_next_attempt ON public.task_assessments USING btree (next_attempt);


--
-- Name: ix_task_plans_quest_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_task_plans_quest_id ON public.task_plans USING btree (quest_id);


--
-- Name: ix_tasks_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_tasks_user_id ON public.tasks USING btree (user_id);


--
-- Name: ix_users_external_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX ix_users_external_id ON public.users USING btree (external_id);


--
-- Name: companion_profiles fk_companion_profiles_user_id_users; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.companion_profiles
    ADD CONSTRAINT fk_companion_profiles_user_id_users FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: daily_chat_usage fk_daily_chat_usage_user_id_users; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.daily_chat_usage
    ADD CONSTRAINT fk_daily_chat_usage_user_id_users FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: friendships fk_friendships_friend_id_users; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.friendships
    ADD CONSTRAINT fk_friendships_friend_id_users FOREIGN KEY (friend_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: friendships fk_friendships_user_id_users; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.friendships
    ADD CONSTRAINT fk_friendships_user_id_users FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: quest_members fk_quest_members_quest_id_quests; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.quest_members
    ADD CONSTRAINT fk_quest_members_quest_id_quests FOREIGN KEY (quest_id) REFERENCES public.quests(id) ON DELETE CASCADE;


--
-- Name: quest_members fk_quest_members_user_id_users; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.quest_members
    ADD CONSTRAINT fk_quest_members_user_id_users FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: quests fk_quests_user_id_users; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.quests
    ADD CONSTRAINT fk_quests_user_id_users FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: recovery_keys fk_recovery_keys_user_id_users; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.recovery_keys
    ADD CONSTRAINT fk_recovery_keys_user_id_users FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: task_assessments fk_task_assessments_task_id_tasks; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.task_assessments
    ADD CONSTRAINT fk_task_assessments_task_id_tasks FOREIGN KEY (task_id) REFERENCES public.tasks(id) ON DELETE CASCADE;


--
-- Name: task_checklist_items fk_task_checklist_items_task_id_tasks; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.task_checklist_items
    ADD CONSTRAINT fk_task_checklist_items_task_id_tasks FOREIGN KEY (task_id) REFERENCES public.tasks(id) ON DELETE CASCADE;


--
-- Name: task_plans fk_task_plans_quest_id_quests; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.task_plans
    ADD CONSTRAINT fk_task_plans_quest_id_quests FOREIGN KEY (quest_id) REFERENCES public.quests(id) ON DELETE SET NULL;


--
-- Name: task_plans fk_task_plans_task_id_tasks; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.task_plans
    ADD CONSTRAINT fk_task_plans_task_id_tasks FOREIGN KEY (task_id) REFERENCES public.tasks(id) ON DELETE CASCADE;


--
-- Name: task_routines fk_task_routines_task_id_tasks; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.task_routines
    ADD CONSTRAINT fk_task_routines_task_id_tasks FOREIGN KEY (task_id) REFERENCES public.tasks(id) ON DELETE CASCADE;


--
-- Name: tasks fk_tasks_user_id_users; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tasks
    ADD CONSTRAINT fk_tasks_user_id_users FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: workspace_changes fk_workspace_changes_user_id_users; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.workspace_changes
    ADD CONSTRAINT fk_workspace_changes_user_id_users FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- PostgreSQL database dump complete
--

\unrestrict ce1G6ev2xMZu9DQQhBFP3bd6SoeWgH1riPzv9kY6O22gwLPlexMsWAOXOgOtetT

