package com.hms.common;

import tools.jackson.core.JsonGenerator;
import tools.jackson.databind.SerializationContext;
import tools.jackson.databind.ValueSerializer;

/**
 * Staff personal details (NIC, phone, email, salary, join date) are written as null for everyone except the administrator;
 * other roles only need doctors' names, specialities and clinic times.
 */
public class StaffPrivate extends ValueSerializer<Object> {
    @Override
    public void serialize(Object value, JsonGenerator gen, SerializationContext ctxt) {
        if (!Current.has("ROLE_ADMIN") && !Current.has(Perms.STAFF_MANAGE)) gen.writeNull();
        else ctxt.writeValue(gen, value);
    }
}